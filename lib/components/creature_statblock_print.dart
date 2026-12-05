import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter/widgets.dart' show Matrix4;
import 'package:gmdex/components/creature_calculations.dart';
import 'package:gmdex/models/creature.dart';
import 'package:gmdex/models/statblock_print_style.dart';
import 'package:gmdex/theme/apptheme.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

/// Set this to an asset path after adding the image to pubspec.yaml.
const String decorativeStatblockBackgroundAssetPath =
    'assets/wooden-floor-background.jpg';
const String dividerStatblock = 'assets/divider.svg';
const String printTop = 'assets/printTop.svg';
const String printBottom = 'assets/printBottom.svg';

// Metamorphous has no bold font file; a thin outline gives it a bold weight.
const double _boldTextStrokeWidth = 0.0625;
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
  final desiredWidth = switch (width) {
    StatblockPrintWidth.narrow => pageFormat.width / 3,
    StatblockPrintWidth.half => pageFormat.width / 2,
    StatblockPrintWidth.full => pageFormat.width - 2 * pageMargin,
  };
  final leftMargin = width == StatblockPrintWidth.full
      ? pageMargin
      : math.min(pageMargin, (pageFormat.width - desiredWidth) / 2);
  final rightMargin = width == StatblockPrintWidth.full
      ? pageMargin
      : pageFormat.width - leftMargin - desiredWidth;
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
  for (final creature in creatures) {
    _addCreatureStatblockPages(
      document,
      creature,
      pageFormat,
      style: style,
      width: width,
      leftMargin: leftMargin,
      rightMargin: rightMargin,
      pageMargin: pageMargin,
      backgroundBytes: backgroundBytes,
      dividerSvg: dividerSvg,
      topSvg: topSvg,
      bottomSvg: bottomSvg,
    );
  }
  return document.save();
}

void _addCreatureStatblockPages(
  pw.Document document,
  Creature creature,
  PdfPageFormat pageFormat, {
  required StatblockPrintStyle style,
  required StatblockPrintWidth width,
  required double leftMargin,
  required double rightMargin,
  required double pageMargin,
  required Uint8List? backgroundBytes,
  required String dividerSvg,
  required String topSvg,
  required String bottomSvg,
}) {
  final textColor = style == StatblockPrintStyle.blackAndWhite
      ? PdfColors.black
      : null;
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
  final dividerColor =
      textColor ?? PdfColor.fromInt(AppColors.print.toARGB32());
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

  pw.Widget ornament(String svg) => pw.SvgImage(
    svg: svg,
    width: double.infinity,
    // Let contain derive the height from the SVG's viewBox and available width.
    height: double.infinity,
    fit: pw.BoxFit.contain,
    colorFilter: dividerColor,
  );
  pw.Widget section(String title) => pw.Container(
    width: double.infinity,
    margin: const pw.EdgeInsets.only(top: 8, bottom: 5),
    child: pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        _PrintText(title, style: sectionStyle),
        pw.SizedBox(height: 3),
        ornament(dividerSvg),
      ],
    ),
  );
  pw.Widget separator() => pw.Container(
    width: double.infinity,
    margin: const pw.EdgeInsets.only(top: 8, bottom: 5),
    child: ornament(dividerSvg),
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
    _PrintText(creature.name, style: titleStyle),
    pw.Container(
      width: double.infinity,
      margin: const pw.EdgeInsets.only(top: 4, bottom: 7),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          _PrintText(
            '${creature.size ?? ''} ${creature.type ?? ''}, ${creature.alignment ?? ''}',
            style: subtitleStyle,
          ),
          pw.SizedBox(height: 5),
          ornament(dividerSvg),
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

  document.addPage(
    pw.MultiPage(
      pageTheme: pw.PageTheme(
        pageFormat: pageFormat,
        margin: pw.EdgeInsets.fromLTRB(
          leftMargin,
          pageMargin,
          rightMargin,
          pageMargin,
        ),
        buildBackground: backgroundBytes == null
            ? null
            : (_) => pw.FullPage(
                ignoreMargins: true,
                child: pw.Image(
                  pw.MemoryImage(backgroundBytes),
                  fit: pw.BoxFit.cover,
                ),
              ),
      ),
      header: (_) => pw.Padding(
        padding: const pw.EdgeInsets.only(bottom: 7),
        child: ornament(topSvg),
      ),
      footer: (_) => pw.Padding(
        padding: const pw.EdgeInsets.only(top: 7),
        child: ornament(bottomSvg),
      ),
      build: (_) => content,
    ),
  );
}
