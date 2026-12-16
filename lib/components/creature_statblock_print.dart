import 'dart:typed_data';

import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter/widgets.dart' show BuildContext, Matrix4;
import 'package:gmdex/components/creature_calculations.dart';
import 'package:gmdex/components/print_dialog.dart';
import 'package:gmdex/models/creature.dart';
import 'package:gmdex/models/statblock_print_style.dart';
import 'package:gmdex/theme/apptheme.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

/// Uses a custom Windows dialog to avoid the native dialog's heap corruption.
Future<void> printCreatureStatblocks(
  BuildContext context,
  List<Creature> creatures, {
  required String name,
  required StatblockPrintStyle style,
  required StatblockPrintWidth width,
}) async {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.windows) {
    await Printing.layoutPdf(
      name: name,
      onLayout: (format) =>
          buildCreatureStatblocksPdf(creatures, format, style: style, width: width),
    );
    return;
  }

  final choice = await showPrintDialog(context);
  if (choice == null) return;
  await Printing.directPrintPdf(
    printer: choice.printer,
    name: name,
    format: choice.format,
    usePrinterSettings: false,
    dynamicLayout: false,
    onLayout: (format) => buildCreatureStatblocksPdf(
      creatures,
      format,
      style: style,
      width: width,
    ),
  );
}

/// Set this to an asset path after adding the image to pubspec.yaml.
const String decorativeStatblockBackgroundAssetPath =
    'assets/wooden-floor-background.jpg';
const String dividerStatblock = 'assets/divider.svg';
const String printTop = 'assets/printTop.svg';
const String printBottom = 'assets/printBottom.svg';

// Metamorphous has no bold font file; a thin outline gives it a bold weight.
const double _boldTextStrokeWidth = 0.03125;
const double _italicTextSkew = 0.2;

class _PrintText extends pw.RichText {
  _PrintText(String text, {required pw.TextStyle style, bool span = false})
    : _strokeColor = style.color ?? PdfColors.black,
      _italic = style.fontStyle == pw.FontStyle.italic,
      super(
        text: pw.TextSpan(text: text, style: style),
        overflow: span ? pw.TextOverflow.span : pw.TextOverflow.visible,
      );

  _PrintText.rich({required super.text, required PdfColor color})
    : _strokeColor = color,
      _italic = false;

  final PdfColor _strokeColor;
  final bool _italic;

  pw.RichTextContext snapshot() => cloneContext() as pw.RichTextContext;

  void applySnapshot(pw.WidgetContext context) => applyContext(context);

  void continueFrom(pw.RichTextContext context) => restoreContext(context);

  @override
  void paint(pw.Context context) {
    context.canvas
      ..saveContext()
      ..setStrokeColor(_strokeColor)
      ..setLineWidth(_boldTextStrokeWidth);
    if (_italic) {
      final transform = Matrix4.identity()
        ..setEntry(0, 1, _italicTextSkew)
        ..setEntry(0, 3, -_italicTextSkew * box!.bottom);
      context.canvas.setTransform(transform);
    }
    super.paint(context);
    context.canvas.restoreContext();
  }
}

enum _OrnamentKind { top, bottom, divider }

// Points per SVG unit. The end caps always render at this fixed scale; only the
// straight middle of each ornament stretches to fill the column.
const double _fullOrnamentScale = 3.0;
const double _narrowOrnamentScale = 1.0;
// Slices overlap by this many SVG units so no hairline seam shows.
const double _ornamentOverlap = 0.5;

final _viewBoxPattern = RegExp(r'viewBox="([^"]+)"');

pw.Widget _buildOrnament(
  String svg, {
  required double straightStart,
  required double straightEnd,
  required double scale,
  required PdfColor color,
}) {
  final viewBox = _viewBoxPattern
      .firstMatch(svg)!
      .group(1)!
      .split(RegExp(r'\s+'))
      .map(double.parse)
      .toList();
  final minX = viewBox[0];
  final minY = viewBox[1];
  final fullWidth = viewBox[2];
  final height = viewBox[3];
  final leftEnd = straightStart + _ornamentOverlap;
  final rightStart = straightEnd - _ornamentOverlap;

  pw.Widget slice(double x, double w, {bool stretch = false}) => pw.SvgImage(
    svg: svg.replaceFirst(_viewBoxPattern, 'viewBox="$x $minY $w $height"'),
    width: stretch ? double.infinity : w * scale,
    height: height * scale,
    fit: pw.BoxFit.fill,
    colorFilter: color,
  );

  final leftWidth = (leftEnd - minX) * scale;
  final rightWidth = (minX + fullWidth - rightStart) * scale;
  return pw.SizedBox(
    width: double.infinity,
    height: height * scale,
    child: pw.Stack(
      children: [
        pw.Positioned(
          left: leftWidth - _ornamentOverlap * scale,
          right: rightWidth - _ornamentOverlap * scale,
          top: 0,
          bottom: 0,
          child: slice(
            straightStart,
            straightEnd - straightStart,
            stretch: true,
          ),
        ),
        pw.Positioned(
          left: 0,
          top: 0,
          child: slice(minX, leftEnd - minX),
        ),
        pw.Positioned(
          right: 0,
          top: 0,
          child: slice(rightStart, minX + fullWidth - rightStart),
        ),
      ],
    ),
  );
}

Future<Uint8List> buildCreatureStatblockPdf(
  Creature creature,
  PdfPageFormat pageFormat, {
  StatblockPrintStyle style = StatblockPrintStyle.gmdexPrintFriendly,
  StatblockPrintWidth width = StatblockPrintWidth.full,
}) => buildCreatureStatblocksPdf(
  [creature],
  pageFormat,
  style: style,
  width: width,
);

Future<Uint8List> buildCreatureStatblocksPdf(
  List<Creature> creatures,
  PdfPageFormat pageFormat, {
  StatblockPrintStyle style = StatblockPrintStyle.gmdexPrintFriendly,
  StatblockPrintWidth width = StatblockPrintWidth.full,
}) async {
  if (creatures.isEmpty) {
    throw ArgumentError.value(creatures, 'creatures', 'Must not be empty');
  }
  const pageMargin = 36.0;
  const columnGap = 12.0;
  final desiredWidth = switch (width) {
    StatblockPrintWidth.narrow =>
      (pageFormat.width - 2 * pageMargin - 2 * columnGap) / 3,
    StatblockPrintWidth.full => pageFormat.width - 2 * pageMargin,
  };
  Uint8List? backgroundBytes;
  if (style == StatblockPrintStyle.decorative) {
    final background = await rootBundle.load(
      decorativeStatblockBackgroundAssetPath,
    );
    backgroundBytes = background.buffer.asUint8List();
  }
  final dividerSvg = await rootBundle.loadString(dividerStatblock);
  final topSvg = await rootBundle.loadString(printTop);
  final bottomSvg = await rootBundle.loadString(printBottom);

  final font = pw.Font.ttf(
    await rootBundle.load('assets/google_fonts/Metamorphous-Regular.ttf'),
  );
  final document = pw.Document(
    title: creatures.length == 1
        ? '${creatures.single.name}.pdf'
        : 'Creature statblocks.pdf',
    theme: pw.ThemeData.withFont(
      base: font,
      bold: font,
      italic: font,
      boldItalic: font,
    ),
  );
  if (desiredWidth <= 0 || pageFormat.height <= 2 * pageMargin) {
    throw ArgumentError.value(pageFormat, 'pageFormat', 'Page is too small');
  }
  final ordered = [...creatures];
  if (width == StatblockPrintWidth.narrow && creatures.length > 1) {
    final measureDocument = pw.Document(theme: document.theme);
    final measurePage = PdfPage(
      measureDocument.document,
      pageFormat: pageFormat,
    );
    final measureContext = pw.Context(
      document: measureDocument.document,
      page: measurePage,
      canvas: measurePage.getGraphics(),
    ).inheritFrom(document.theme!);
    final measured = <({Creature creature, double length, int index})>[];
    for (var index = 0; index < creatures.length; index++) {
      final content = _buildCreatureStatblockContent(
        creatures[index],
        style: style,
        width: width,
        dividerSvg: dividerSvg,
        topSvg: topSvg,
        bottomSvg: bottomSvg,
      );
      final length = _layoutStatblockContent(
        content,
        desiredWidth,
        pageFormat.height - 2 * pageMargin,
        (_) => measureContext,
        left: pageMargin,
        top: pageFormat.height - pageMargin,
        paint: false,
      );
      measured.add((creature: creatures[index], length: length, index: index));
    }
    measured.sort((a, b) {
      final comparison = a.length.compareTo(b.length);
      return comparison == 0 ? a.index.compareTo(b.index) : comparison;
    });
    ordered
      ..clear()
      ..addAll(measured.map((entry) => entry.creature));
  }
  final columnsPerGroup = width == StatblockPrintWidth.narrow ? 3 : 1;
  for (var group = 0; group < ordered.length; group += columnsPerGroup) {
    final contexts = <pw.Context>[];
    pw.Context pageContext(int index) {
      while (contexts.length <= index) {
        final page = PdfPage(document.document, pageFormat: pageFormat);
        final context = pw.Context(
          document: document.document,
          page: page,
          canvas: page.getGraphics(),
        ).inheritFrom(document.theme!);
        if (backgroundBytes != null) {
          pw.Widget.draw(
            pw.Image(pw.MemoryImage(backgroundBytes), fit: pw.BoxFit.cover),
            context: context,
            constraints: pw.BoxConstraints.tightFor(
              width: pageFormat.width,
              height: pageFormat.height,
            ),
            offset: PdfPoint.zero,
          );
        }
        contexts.add(context);
      }
      return contexts[index];
    }

    for (
      var column = 0;
      column < columnsPerGroup && group + column < ordered.length;
      column++
    ) {
      final content = _buildCreatureStatblockContent(
        ordered[group + column],
        style: style,
        width: width,
        dividerSvg: dividerSvg,
        topSvg: topSvg,
        bottomSvg: bottomSvg,
      );
      _layoutStatblockContent(
        content,
        desiredWidth,
        pageFormat.height - 2 * pageMargin,
        pageContext,
        left: pageMargin + column * (desiredWidth + columnGap),
        top: pageFormat.height - pageMargin,
        paint: true,
      );
    }
  }
  return document.save();
}

List<pw.Widget> _buildCreatureStatblockContent(
  Creature creature, {
  required StatblockPrintStyle style,
  required StatblockPrintWidth width,
  required String dividerSvg,
  required String topSvg,
  required String bottomSvg,
}) {
  final isGmdexPrintFriendly = style == StatblockPrintStyle.gmdexPrintFriendly;
  final textColor = isGmdexPrintFriendly ? null : PdfColors.black;
  final fontSizeReduction = width == StatblockPrintWidth.narrow ? 2.0 : 0.0;
  final bodyStyle = pw.TextStyle(
    fontSize: 9 - fontSizeReduction,
    fontWeight: pw.FontWeight.bold,
    color: textColor,
    renderingMode: PdfTextRenderingMode.fillAndStroke,
  );
  final labelStyle = bodyStyle.copyWith(fontStyle: pw.FontStyle.italic);
  final titleStyle = bodyStyle.copyWith(fontSize: 22 - fontSizeReduction);
  final subtitleStyle = bodyStyle.copyWith(
    fontSize: 10 - fontSizeReduction,
    fontStyle: pw.FontStyle.italic,
  );
  final dividerColor = isGmdexPrintFriendly
      ? PdfColor.fromInt(AppColors.print.toARGB32())
      : PdfColors.black;
  final sectionStyle = bodyStyle.copyWith(
    fontSize: 12 - fontSizeReduction,
    color: dividerColor,
  );
  final traitNameStyle = labelStyle;
  final actionStyle = labelStyle;

  pw.Widget detail(String label, String? value) {
    if (value == null || value.trim().isEmpty) {
      return pw.SizedBox();
    }
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 3),
      child: _PrintText.rich(
        color: textColor ?? PdfColors.black,
        text: pw.TextSpan(
          children: [
            pw.TextSpan(text: '$label ', style: labelStyle),
            pw.TextSpan(text: value, style: bodyStyle),
          ],
        ),
      ),
    );
  }

  pw.Widget ornament(_OrnamentKind kind) {
    final (svg, span) = switch (kind) {
      _OrnamentKind.top => (topSvg, (16.93, 184.32)),
      _OrnamentKind.bottom => (bottomSvg, (19.06, 174.32)),
      _OrnamentKind.divider => (dividerSvg, (19.21, 188.3)),
    };
    return _buildOrnament(
      svg,
      straightStart: span.$1,
      straightEnd: span.$2,
      scale: width == StatblockPrintWidth.narrow
          ? _narrowOrnamentScale
          : _fullOrnamentScale,
      color: dividerColor,
    );
  }
  pw.Widget section(String title) => pw.Container(
    width: double.infinity,
    margin: pw.EdgeInsets.only(top: width == StatblockPrintWidth.narrow ? 4 : 8, bottom: width == StatblockPrintWidth.narrow ? 3 : 5),
    child: pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        _PrintText(title, style: sectionStyle),
        pw.SizedBox(height: 2),
        ornament(_OrnamentKind.divider),
      ],
    ),
  );
  pw.Widget separator() => pw.Container(
    width: double.infinity,
    margin: pw.EdgeInsets.only(top: width == StatblockPrintWidth.narrow ? 4 : 8, bottom: width == StatblockPrintWidth.narrow ? 3 : 5),
    child: ornament(_OrnamentKind.divider),
  );

  final abilityScores = <(String, int, int)>[
    (
      'STR',
      creature.abilityScores.strength,
      creature.abilityScores.strengthModifier,
    ),
    (
      'DEX',
      creature.abilityScores.dexterity,
      creature.abilityScores.dexterityModifier,
    ),
    (
      'CON',
      creature.abilityScores.constitution,
      creature.abilityScores.constitutionModifier,
    ),
    (
      'INT',
      creature.abilityScores.intelligence,
      creature.abilityScores.intelligenceModifier,
    ),
    (
      'WIS',
      creature.abilityScores.wisdom,
      creature.abilityScores.wisdomModifier,
    ),
    (
      'CHA',
      creature.abilityScores.charisma,
      creature.abilityScores.charismaModifier,
    ),
  ];
  final speeds = [
    if ((creature.speed.walk ?? 0) > 0) '${creature.speed.walk} ft.',
    if ((creature.speed.fly ?? 0) > 0) 'fly ${creature.speed.fly} ft.',
    if ((creature.speed.climb ?? 0) > 0) 'climb ${creature.speed.climb} ft.',
    if ((creature.speed.swim ?? 0) > 0) 'swim ${creature.speed.swim} ft.',
    if ((creature.speed.burrow ?? 0) > 0) 'burrow ${creature.speed.burrow} ft.',
    if (creature.speed.condition?.trim().isNotEmpty == true)
      creature.speed.condition!,
  ].join(', ');
  final savingThrows =
      <(String, int?)>[
            ('Str', creature.savingThrows.strength),
            ('Dex', creature.savingThrows.dexterity),
            ('Con', creature.savingThrows.constitution),
            ('Int', creature.savingThrows.intelligence),
            ('Wis', creature.savingThrows.wisdom),
            ('Cha', creature.savingThrows.charisma),
          ]
          .where((entry) => entry.$2 != null)
          .map((entry) => '${entry.$1} ${entry.$2! >= 0 ? '+' : ''}${entry.$2}')
          .join(', ');
  final skills = creature.skills;
  final skillValues =
      <(String, String?)>[
            ('Acrobatics', skills?.acrobatics),
            ('Animal Handling', skills?.animalHandling),
            ('Arcana', skills?.arcana),
            ('Athletics', skills?.athletics),
            ('Deception', skills?.deception),
            ('History', skills?.history),
            ('Insight', skills?.insight),
            ('Intimidation', skills?.intimidation),
            ('Investigation', skills?.investigation),
            ('Medicine', skills?.medicine),
            ('Nature', skills?.nature),
            ('Perception', skills?.perception),
            ('Performance', skills?.performance),
            ('Persuasion', skills?.persuasion),
            ('Religion', skills?.religion),
            ('Sleight of Hand', skills?.sleightOfHand),
            ('Stealth', skills?.stealth),
            ('Survival', skills?.survival),
          ]
          .where((entry) => entry.$2 != null)
          .map((entry) => '${entry.$1} ${entry.$2}')
          .join(', ');
  final hitPointFormula = creature.hitPointFormula?.trim() ?? '';
  final challengeRating = tryParseFraction(creature.challengeRating.cr);
  final proficiencyBonus =
      creature.proficiencyBonus?.toInt() ??
      proficiencyBonusCalc(challengeRating ?? 2);

  final content = <pw.Widget>[
    pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 7),
      child: ornament(_OrnamentKind.top),
    ),
    _PrintText(creature.name, style: titleStyle),
    pw.Container(
      width: double.infinity,
      margin: const pw.EdgeInsets.only(top: 4, bottom: 4),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          _PrintText(
            '${creature.size ?? ''} ${creature.type ?? ''}, ${creature.alignment ?? ''}',
            style: subtitleStyle,
          ),
          pw.SizedBox(height: 3),
          ornament(_OrnamentKind.divider),
        ],
      ),
    ),
    detail(
      'Armor Class:',
      '${creature.armorClass.ac}, ${creature.armorClass.type}',
    ),
    detail(
      'Hit Points:',
      '${creature.hitPoints}${hitPointFormula.isEmpty ? '' : ' ($hitPointFormula)'}',
    ),
    detail('Speed:', speeds),
    section('Ability Scores'),
    pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        for (final (label, score, modifier) in abilityScores)
          pw.Expanded(
            child: pw.Column(
              children: [
                _PrintText(label, style: labelStyle),
                if (width == StatblockPrintWidth.narrow)
                  pw.Padding(
                    padding: const pw.EdgeInsets.symmetric(horizontal: 1),
                    child: pw.FittedBox(
                      fit: pw.BoxFit.scaleDown,
                      child: _PrintText(
                        '$score (${modifier >= 0 ? '+' : ''}$modifier)',
                        style: bodyStyle,
                      ),
                    ),
                  )
                else
                  _PrintText(
                    '$score (${modifier >= 0 ? '+' : ''}$modifier)',
                    style: bodyStyle,
                  ),
              ],
            ),
          ),
      ],
    ),
    separator(),
    detail('Saving Throws:', savingThrows),
    detail('Skills:', skillValues),
    detail('Damage Vulnerabilities:', creature.damageVulnerable),
    detail('Damage Resistances:', creature.damageResist),
    detail('Damage Immunities:', creature.damageImmune),
    detail('Condition Immunities:', creature.conditionImmune),
    detail('Senses:', creature.senses),
    detail('Languages:', creature.languages),
    detail(
      'Challenge:',
      '${creature.challengeRating}   Prof Bonus: +$proficiencyBonus',
    ),
  ];

  final traits = creature.traits ?? const <CreatureTrait>[];
  if (traits.isNotEmpty) content.add(separator());
  for (final trait in traits) {
    content
      ..add(_PrintText(trait.name, style: traitNameStyle))
      ..add(_PrintText(trait.description, style: bodyStyle))
      ..add(pw.SizedBox(height: 7));
  }

  final spellcasting = creature.spellCasting;
  if (spellcasting != null) {
    if (spellcasting.innateSpell != null) {
      content
        ..add(section('Innate Spellcasting'))
        ..add(_PrintText(spellcasting.headerEntries, style: bodyStyle));
      for (final entry in spellcasting.innateSpell!.entries) {
        content.add(
          detail(
            '${innateSpellFrequencyName(entry.key)}:',
            entry.value.join(', '),
          ),
        );
      }
    }
    if (spellcasting.spells != null) {
      content
        ..add(section('Spellcasting'))
        ..add(_PrintText(spellcasting.headerEntries, style: bodyStyle));
      for (final entry in spellcasting.spells!.entries) {
        final level = spellLevelNames[entry.key] ?? '${entry.key}th level';
        final slots = entry.key == 0
            ? ' (at will)'
            : ' (${entry.value.slots ?? 0} slots)';
        content.add(detail('$level$slots:', entry.value.spells.join(', ')));
      }
      if (spellcasting.footerEntries != null) {
        content.add(_PrintText(spellcasting.footerEntries!, style: bodyStyle));
      }
    }
  }

  final groupedActions = <ActionType, List<CreatureAction>>{};
  for (final action in creature.actions ?? const <CreatureAction>[]) {
    groupedActions.putIfAbsent(action.type, () => []).add(action);
  }
  for (final entry in groupedActions.entries) {
    content.add(section(entry.key.displayName));
    for (final action in entry.value) {
      if (action.name.isNotEmpty) {
        content.add(
          pw.Padding(
            padding: const pw.EdgeInsets.only(bottom: 2),
            child: _PrintText(action.name, style: actionStyle),
          ),
        );
      }
      content
        ..add(_PrintText(action.description, style: bodyStyle, span: true))
        ..add(pw.SizedBox(height: 7));
    }
  }

  final regionalEffect = creature.regionalEffect;
  if (regionalEffect != null) {
    content
      ..add(section('Regional Effects'))
      ..add(_PrintText(regionalEffect.blurb, style: bodyStyle));
    for (final point in regionalEffect.bulletPoints) {
      content.add(
        pw.Padding(
          padding: const pw.EdgeInsets.only(left: 8, top: 2),
          child: _PrintText('- $point', style: bodyStyle),
        ),
      );
    }
    if (regionalEffect.blurbEnd != null) {
      content.add(_PrintText(regionalEffect.blurbEnd!, style: bodyStyle));
    }
  }

  content.add(
    pw.Padding(
      padding: const pw.EdgeInsets.only(top: 7),
      child: ornament(_OrnamentKind.bottom),
    ),
  );
  return content;
}

double _layoutStatblockContent(
  List<pw.Widget> content,
  double width,
  double pageHeight,
  pw.Context Function(int) pageContext, {
  required double left,
  required double top,
  required bool paint,
}) {
  final constraints = pw.BoxConstraints(maxWidth: width);
  // Keep the final text and its trailing ornament on the same page.
  var lastText = content.length - 2;
  while (content[lastText] is pw.SizedBox) {
    lastText--;
  }
  var trailingHeight = 0.0;
  final initialContext = pageContext(0);
  for (final child in content.skip(lastText + 1)) {
    child.layout(initialContext, constraints, parentUsesSize: false);
    trailingHeight += child.box!.height;
  }
  if (trailingHeight >= pageHeight) {
    throw StateError('The statblock ornament cannot fit on the page.');
  }
  var page = 0;
  var remaining = pageHeight;
  var used = 0.0;
  var index = 0;
  pw.RichTextContext? continuation;
  while (index < content.length) {
    final child = content[index];
    final context = pageContext(page);
    final available = index == lastText
        ? remaining - trailingHeight
        : remaining;
    if (available <= 0) {
      if (remaining == pageHeight) {
        throw StateError('The end of the statblock cannot fit on the page.');
      }
      page++;
      remaining = pageHeight;
      continue;
    }
    final spanning = child is _PrintText && child.canSpan ? child : null;
    if (spanning != null && continuation != null) {
      spanning.continueFrom(continuation);
      continuation = null;
    }
    final saved = spanning?.snapshot();
    child.layout(context, constraints, parentUsesSize: false);
    var height = child.box!.height;
    if (height > available) {
      if (spanning == null) {
        if (height > pageHeight - (index == lastText ? trailingHeight : 0)) {
          throw StateError('A statblock element is taller than the page.');
        }
        page++;
        remaining = pageHeight;
        continue;
      }
      // Rewind the text layout before measuring the portion that fits.
      spanning.applySnapshot(saved!);
      child.layout(
        context,
        constraints.copyWith(maxHeight: available),
        parentUsesSize: false,
      );
      height = child.box!.height;
      final next = spanning.snapshot();
      if (height <= 0 || next.spanEnd <= next.spanStart) {
        spanning.applySnapshot(saved);
        if (remaining == pageHeight) {
          throw StateError('Statblock text cannot fit on the page.');
        }
        page++;
        remaining = pageHeight;
        continue;
      }
      continuation = next;
    }
    remaining -= height;
    used += height;
    if (paint) {
      child.box = child.box!.copyWith(
        left: left,
        bottom: top - (pageHeight - remaining),
      );
      child.paint(context);
    }
    if (continuation != null) {
      page++;
      remaining = pageHeight;
    } else {
      index++;
    }
  }
  return used;
}
