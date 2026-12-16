import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gmdex/components/creature_statblock_print.dart';
import 'package:gmdex/components/statblock.dart';
import 'package:gmdex/models/creature.dart';
import 'package:gmdex/models/statblock_print_style.dart';
import 'package:gmdex/theme/apptheme.dart';
import 'package:pdf/pdf.dart';

void main() {
  test('builds a PDF for every print style', () async {
    final pdfs = <StatblockPrintStyle, List<int>>{};
    for (final style in StatblockPrintStyle.values) {
      final pdf = await buildCreatureStatblockPdf(
        _creature,
        PdfPageFormat.a4,
        style: style,
      );
      pdfs[style] = pdf;

      expect(String.fromCharCodes(pdf.take(5)), '%PDF-');
      expect(pdf.length, greaterThan(1000));
    }

    expect(
      pdfs[StatblockPrintStyle.blackAndWhite],
      isNot(equals(pdfs[StatblockPrintStyle.gmdexPrintFriendly])),
    );
  });

  test('batch printing uses columns only for narrow width', () async {
    for (final style in StatblockPrintStyle.values) {
      for (final width in StatblockPrintWidth.values) {
        final single = await buildCreatureStatblockPdf(
          _creature,
          PdfPageFormat.a4,
          style: style,
          width: width,
        );
        final batch = await buildCreatureStatblocksPdf(
          [_creature, _creature],
          PdfPageFormat.a4,
          style: style,
          width: width,
        );
        int pages(List<int> pdf) =>
            RegExp(r'/Type\s*/Page\b').allMatches(latin1.decode(pdf)).length;
        int runs(List<int> pdf) =>
            RegExp(r'\bBT\b').allMatches(_pdfPageContent(pdf)).length;
        expect(
          pages(batch),
          width == StatblockPrintWidth.narrow
              ? pages(single)
              : pages(single) * 2,
        );
        expect(runs(batch), runs(single) * 2);
      }
    }
    expect(
      () => buildCreatureStatblocksPdf([], PdfPageFormat.a4),
      throwsArgumentError,
    );
    expect(
      () => buildCreatureStatblockPdf(
        _creature,
        const PdfPageFormat(90, 500),
        width: StatblockPrintWidth.narrow,
      ),
      throwsArgumentError,
    );
  });

  test(
    'SVG ornaments keep fixed-size end caps, stretch only the straight middle, and use the print color',
    () async {
      for (final format in [
        PdfPageFormat.a4,
        PdfPageFormat.letter,
        PdfPageFormat.letter.landscape,
      ]) {
        for (final width in StatblockPrintWidth.values) {
          final expectedWidth = switch (width) {
            StatblockPrintWidth.narrow => (format.width - 96) / 3,
            StatblockPrintWidth.full => format.width - 72,
          };
          final scale = width == StatblockPrintWidth.narrow ? 1.0 : 3.0;
          for (final style in StatblockPrintStyle.values) {
            final pdf = await buildCreatureStatblockPdf(
              _creature,
              format,
              style: style,
              width: width,
            );
            _expectPageOrnaments(pdf, format, width, style);
            final dividers = RegExp(
              r'0 -?0 ([0-9.]+) ([0-9.]+) re W n ([0-9.]+) 0 -?0 (-?[0-9.]+) '
              r'[-0-9.]+ [-0-9.]+ cm q q q '
              r'([0-9.]+) ([0-9.]+) ([0-9.]+) rg 12\.00165 80\.16839 m',
            ).allMatches(_pdfPageContent(pdf)).toList();
            final color = style == StatblockPrintStyle.gmdexPrintFriendly
                ? PdfColor.fromInt(AppColors.print.toARGB32())
                : PdfColors.black;
            final expectedColor = [color.red, color.green, color.blue];
            final reason = '${format.width} ${width.name} ${style.name}';
            // Eight dividers, each drawn as middle, left cap, right cap.
            expect(dividers, hasLength(24), reason: reason);
            for (var i = 0; i < dividers.length; i += 3) {
              final middle = dividers[i];
              final left = dividers[i + 1];
              final right = dividers[i + 2];
              for (final divider in [middle, left, right]) {
                expect(
                  double.parse(divider[2]!),
                  closeTo(6.211 * scale, 0.01),
                  reason: reason,
                );
                expect(
                  double.parse(divider[4]!),
                  closeTo(-scale, 0.00001),
                  reason: reason,
                );
                for (var index = 0; index < expectedColor.length; index++) {
                  expect(
                    double.parse(divider[index + 5]!),
                    closeTo(expectedColor[index], 0.00001),
                    reason: reason,
                  );
                }
              }
              for (final cap in [left, right]) {
                expect(
                  double.parse(cap[3]!),
                  closeTo(scale, 0.00001),
                  reason: reason,
                );
              }
              final totalWidth =
                  double.parse(left[1]!) +
                  double.parse(middle[1]!) +
                  double.parse(right[1]!) -
                  2 * 0.5 * scale;
              expect(totalWidth, closeTo(expectedWidth, 0.01), reason: reason);
            }
          }
        }
      }
    },
  );

  test('ornaments appear only at each statblock start and end', () async {
    final longCreature = Creature(
      name: _creature.name,
      armorClass: _creature.armorClass,
      hitPoints: _creature.hitPoints,
      challengeRating: _creature.challengeRating,
      speed: _creature.speed,
      abilityScores: _creature.abilityScores,
      savingThrows: _creature.savingThrows,
      actions: [
        CreatureAction(
          name: 'Action',
          description: List.filled(700, 'description').join(' '),
          type: ActionType.action,
        ),
      ],
    );
    for (final width in StatblockPrintWidth.values) {
      for (final style in StatblockPrintStyle.values) {
        final pdf = await buildCreatureStatblocksPdf(
          [longCreature, _creature],
          PdfPageFormat.a4,
          width: width,
          style: style,
        );
        expect(
          RegExp(r'/Type\s*/Page\b').allMatches(latin1.decode(pdf)).length,
          greaterThan(1),
        );
        final content = _pdfPageContent(pdf);
        expect(_ornaments(content, isTop: true), hasLength(2));
        expect(_ornaments(content, isTop: false), hasLength(2));
      }
    }
  });

  test(
    'narrow batches group by length and continue in the same column',
    () async {
      Creature creature(int words) => Creature(
        name: 'Creature',
        armorClass: _creature.armorClass,
        hitPoints: _creature.hitPoints,
        challengeRating: _creature.challengeRating,
        speed: _creature.speed,
        abilityScores: _creature.abilityScores,
        savingThrows: _creature.savingThrows,
        actions: [
          CreatureAction(
            name: 'Action',
            description: List.filled(words, 'word').join(' '),
            type: ActionType.action,
          ),
        ],
      );

      final creatures = [
        creature(1200),
        creature(700),
        creature(1),
        creature(200),
      ];
      for (final format in [PdfPageFormat.a4, PdfPageFormat.letter.landscape]) {
        final singles = <List<int>>[];
        for (final value in creatures) {
          singles.add(
            await buildCreatureStatblockPdf(
              value,
              format,
              width: StatblockPrintWidth.narrow,
            ),
          );
        }
        final pdf = await buildCreatureStatblocksPdf(
          creatures,
          format,
          width: StatblockPrintWidth.narrow,
        );
        final pages = _pdfStreams(
          pdf,
        ).where((stream) => RegExp(r'\bBT\b').hasMatch(stream)).toList();
        int pageCount(List<int> data) =>
            RegExp(r'/Type\s*/Page\b').allMatches(latin1.decode(data)).length;
        int textRuns(String stream) =>
            RegExp(r'\bBT\b').allMatches(stream).length;
        final firstGroupPages = pageCount(singles[1]);
        expect(firstGroupPages, greaterThan(1));
        expect(pages.length, firstGroupPages + pageCount(singles[0]));
        expect(
          pages.map(textRuns).reduce((a, b) => a + b),
          singles
              .map((value) => textRuns(_pdfPageContent(value)))
              .reduce((a, b) => a + b),
        );

        final columnWidth = (format.width - 96) / 3;
        final firstTops = _ornaments(pages.first, isTop: true);
        expect(firstTops, hasLength(3));
        for (var column = 0; column < 3; column++) {
          expect(
            double.parse(firstTops[column][1]!),
            closeTo(36 + column * (columnWidth + 12), 0.01),
          );
        }
        final firstBottoms = _ornaments(pages.first, isTop: false);
        expect(firstBottoms, hasLength(2));
        expect(double.parse(firstBottoms[0][1]!), closeTo(36, 0.01));
        expect(
          double.parse(firstBottoms[1][1]!),
          closeTo(36 + columnWidth + 12, 0.01),
        );
        expect(
          double.parse(firstBottoms[0][2]!),
          greaterThan(double.parse(firstBottoms[1][2]!)),
        );
        for (var page = 1; page < firstGroupPages; page++) {
          expect(_ornaments(pages[page], isTop: true), isEmpty);
        }
        final lastFirstGroupBottom = _ornaments(
          pages[firstGroupPages - 1],
          isTop: false,
        );
        expect(lastFirstGroupBottom, hasLength(1));
        expect(
          double.parse(lastFirstGroupBottom.single[1]!),
          closeTo(36 + 2 * (columnWidth + 12), 0.01),
        );
        final secondGroupTops = _ornaments(pages[firstGroupPages], isTop: true);
        expect(secondGroupTops, hasLength(1));
        expect(double.parse(secondGroupTops.single[1]!), closeTo(36, 0.01));
      }
    },
  );

  test('bottom ornament stays with the final text near a page break', () async {
    for (final width in StatblockPrintWidth.values) {
      for (var words = 50; words <= 500; words += 15) {
        final creature = Creature(
          name: 'Creature',
          armorClass: _creature.armorClass,
          hitPoints: _creature.hitPoints,
          challengeRating: _creature.challengeRating,
          speed: _creature.speed,
          abilityScores: _creature.abilityScores,
          savingThrows: _creature.savingThrows,
          actions: [
            CreatureAction(
              name: 'Action',
              description: List.filled(words, 'word').join(' '),
              type: ActionType.action,
            ),
          ],
        );
        final pdf = await buildCreatureStatblockPdf(
          creature,
          PdfPageFormat.a4,
          width: width,
        );
        final bottomStream = _pdfStreams(
          pdf,
        ).singleWhere((stream) => _ornaments(stream, isTop: false).isNotEmpty);
        expect(
          RegExp(r'\bBT\b').hasMatch(bottomStream),
          isTrue,
          reason: '${width.name}, $words words',
        );
      }
    }
  });

  test('narrow width reduces every font size by two points', () async {
    for (final style in StatblockPrintStyle.values) {
      Future<Set<double>> fontSizes(StatblockPrintWidth width) async {
        final pdf = await buildCreatureStatblockPdf(
          _creature,
          PdfPageFormat.a4,
          style: style,
          width: width,
        );
        return RegExp(r'/\S+\s+([0-9.]+)\s+Tf\b')
            .allMatches(_pdfPageContent(pdf))
            .map((match) => double.parse(match[1]!))
            .toSet();
      }

      final fullSizes = await fontSizes(StatblockPrintWidth.full);
      expect(fullSizes, {9.0, 10.0, 12.0, 22.0});
      expect(
        await fontSizes(StatblockPrintWidth.narrow),
        fullSizes.map((size) => size - 2).toSet(),
      );
    }
  });

  test('narrow ability scores fit within their own cells', () async {
    final pdf = await buildCreatureStatblockPdf(
      _creature,
      PdfPageFormat.a4,
      width: StatblockPrintWidth.narrow,
    );
    final clips = RegExp(
      r'q 0 0 ([0-9.]+) [0-9.]+ re W n ([0-9.]+) 0 -?0 [0-9.]+ 0 0 cm q',
    ).allMatches(_pdfPageContent(pdf)).toList();
    expect(clips, hasLength(6));
    final cellWidth = (PdfPageFormat.a4.width - 96) / 18;
    for (final clip in clips) {
      expect(double.parse(clip[1]!), lessThanOrEqualTo(cellWidth - 1.99));
      expect(double.parse(clip[2]!), inInclusiveRange(0.01, 1));
    }
    expect(clips.any((clip) => double.parse(clip[2]!) < 1), isTrue);
  });

  test(
    'uses the print color for headings and dividers only in GMDex Print',
    () async {
      final printColor = PdfColor.fromInt(AppColors.print.toARGB32());
      final expected = [printColor.red, printColor.green, printColor.blue];

      for (final style in StatblockPrintStyle.values) {
        final pdf = await buildCreatureStatblockPdf(
          _creature,
          PdfPageFormat.a4,
          style: style,
        );
        final content = _pdfPageContent(pdf);
        bool hasPrintColor(String operator) =>
            RegExp('([0-9.]+) ([0-9.]+) ([0-9.]+) $operator\\b')
                .allMatches(content)
                .any(
                  (match) => List.generate(
                    3,
                    (index) =>
                        (double.parse(match[index + 1]!) - expected[index])
                            .abs() <
                        0.00001,
                  ).every((matches) => matches),
                );
        final usesPrintColor = style == StatblockPrintStyle.gmdexPrintFriendly;
        expect(hasPrintColor('rg'), usesPrintColor);
        expect(hasPrintColor('RG'), usesPrintColor);
      }
    },
  );

  test('renders all statblock text in bold Metamorphous', () async {
    final pdf = await buildCreatureStatblockPdf(_creature, PdfPageFormat.a4);
    final content = _pdfPageContent(pdf);
    final fonts = RegExp(
      r'/(\S+)\s+[0-9.]+\s+Tf\b',
    ).allMatches(content).map((match) => match[1]).toSet();

    expect(fonts, hasLength(1));
    expect(latin1.decode(pdf), contains('Metamorphous'));
    final textRuns = RegExp(r'\bBT\b').allMatches(content).length;
    final boldRuns = RegExp(r'\b2 Tr\b').allMatches(content).length;
    expect(textRuns, greaterThan(0));
    expect(boldRuns, textRuns);
  });

  test('bold text uses a lighter nonzero outline', () async {
    for (final width in StatblockPrintWidth.values) {
      final pdf = await buildCreatureStatblockPdf(
        _creature,
        PdfPageFormat.a4,
        width: width,
      );
      final outlines = RegExp(
        r'\b0 0 0 RG ([0-9.]+) w(?: 1 0 0\.2 1 -?[0-9.]+ 0 cm)? 0 0 0 rg BT\b',
      ).allMatches(_pdfPageContent(pdf)).toList();
      expect(outlines, isNotEmpty, reason: width.name);
      for (final outline in outlines) {
        expect(double.parse(outline[1]!), greaterThan(0), reason: width.name);
        expect(double.parse(outline[1]!), lessThan(0.0625), reason: width.name);
      }
    }
  });

  test(
    'tighter divider spacing keeps a narrow statblock on a shorter page',
    () async {
      final standard = await buildCreatureStatblockPdf(
        _creature,
        PdfPageFormat.a4,
        width: StatblockPrintWidth.narrow,
      );
      final compact = await buildCreatureStatblockPdf(
        _creature,
        PdfPageFormat(PdfPageFormat.a4.width, 600),
        width: StatblockPrintWidth.narrow,
      );
      expect(
        RegExp(r'/Type\s*/Page\b').allMatches(latin1.decode(compact)),
        hasLength(1),
      );
      expect(
        RegExp(r'\bBT\b').allMatches(_pdfPageContent(compact)).length,
        RegExp(r'\bBT\b').allMatches(_pdfPageContent(standard)).length,
      );
    },
  );

  test(
    'trait and action names are black italic labels, not headings',
    () async {
      Creature creatureWith({
        required int traitCount,
        required String actionName,
      }) => Creature(
        name: _creature.name,
        armorClass: _creature.armorClass,
        hitPoints: _creature.hitPoints,
        challengeRating: _creature.challengeRating,
        speed: _creature.speed,
        abilityScores: _creature.abilityScores,
        savingThrows: _creature.savingThrows,
        traits: List.generate(
          traitCount,
          (index) => CreatureTrait(name: 'Trait $index', description: 'Text.'),
        ),
        actions: [
          CreatureAction(
            name: actionName,
            description: 'Text.',
            type: ActionType.action,
          ),
        ],
      );

      Future<String> render(int traits, String actionName) async =>
          _pdfPageContent(
            await buildCreatureStatblockPdf(
              creatureWith(traitCount: traits, actionName: actionName),
              PdfPageFormat.a4,
            ),
          );

      final oneTrait = await render(1, 'Talon');
      final twoTraits = await render(2, 'Talon');
      final noActionName = await render(1, '');
      final italicTransform = RegExp(r'\b1 0 0\.2 1 -?[0-9.]+ 0 cm\b');
      expect(
        italicTransform.allMatches(twoTraits).length,
        italicTransform.allMatches(oneTrait).length + 1,
      );
      expect(
        italicTransform.allMatches(oneTrait).length,
        italicTransform.allMatches(noActionName).length + 1,
      );
      final blackItalic = RegExp(
        r'\b0 0 0 RG\s+[0-9.]+ w\s+1 0 0\.2 1 -?[0-9.]+ 0 cm\b',
      );
      expect(
        blackItalic.allMatches(twoTraits).length,
        blackItalic.allMatches(oneTrait).length + 1,
      );
      expect(
        blackItalic.allMatches(oneTrait).length,
        blackItalic.allMatches(noActionName).length + 1,
      );

      final color = PdfColor.fromInt(AppColors.print.toARGB32());
      int printColorFills(String content) =>
          RegExp(r'([0-9.]+) ([0-9.]+) ([0-9.]+) rg\b')
              .allMatches(content)
              .where(
                (match) =>
                    [color.red, color.green, color.blue].asMap().entries.every(
                      (entry) =>
                          (double.parse(match[entry.key + 1]!) - entry.value)
                              .abs() <
                          0.00001,
                    ),
              )
              .length;
      expect(printColorFills(twoTraits), printColorFills(oneTrait));
    },
  );

  test('multiple actions remain printable across pages', () async {
    final creature = Creature(
      name: _creature.name,
      armorClass: _creature.armorClass,
      hitPoints: _creature.hitPoints,
      challengeRating: _creature.challengeRating,
      speed: _creature.speed,
      abilityScores: _creature.abilityScores,
      savingThrows: _creature.savingThrows,
      actions: List.generate(
        60,
        (index) => CreatureAction(
          name: 'Action $index',
          description: 'A description of the action.',
          type: ActionType.action,
        ),
      ),
    );
    final pdf = await buildCreatureStatblockPdf(creature, PdfPageFormat.a4);
    final pageCount = RegExp(
      r'/Type\s*/Page\b',
    ).allMatches(latin1.decode(pdf)).length;
    expect(pageCount, greaterThan(1));
  });

  test('a single long action flows across pages without losing text', () async {
    Creature creatureWithDescription(String description) => Creature(
      name: _creature.name,
      armorClass: _creature.armorClass,
      hitPoints: _creature.hitPoints,
      challengeRating: _creature.challengeRating,
      speed: _creature.speed,
      abilityScores: _creature.abilityScores,
      savingThrows: _creature.savingThrows,
      actions: [
        CreatureAction(
          name: 'Action',
          description: description,
          type: ActionType.action,
        ),
      ],
    );

    final short = await buildCreatureStatblockPdf(
      creatureWithDescription('description'),
      PdfPageFormat.a4,
    );
    final shortTextRuns = RegExp(
      r'\bBT\b',
    ).allMatches(_pdfPageContent(short)).length;

    for (final style in StatblockPrintStyle.values) {
      for (final width in StatblockPrintWidth.values) {
        final pdf = await buildCreatureStatblockPdf(
          creatureWithDescription(List.filled(1200, 'description').join(' ')),
          PdfPageFormat.a4,
          style: style,
          width: width,
        );
        final pageCount = RegExp(
          r'/Type\s*/Page\b',
        ).allMatches(latin1.decode(pdf)).length;
        final textRuns = RegExp(
          r'\bBT\b',
        ).allMatches(_pdfPageContent(pdf)).length;
        expect(
          pageCount,
          greaterThan(1),
          reason: '${style.name} ${width.name}',
        );
        expect(
          textRuns,
          shortTextRuns + 1199,
          reason: '${style.name} ${width.name}',
        );
        final shortCreature = creatureWithDescription('description');
        final longCreature = creatureWithDescription(
          List.filled(1200, 'description').join(' '),
        );
        final batch = await buildCreatureStatblocksPdf(
          [longCreature, shortCreature],
          PdfPageFormat.a4,
          style: style,
          width: width,
        );
        final shortForLayout = await buildCreatureStatblockPdf(
          shortCreature,
          PdfPageFormat.a4,
          style: style,
          width: width,
        );
        expect(
          RegExp(r'/Type\s*/Page\b').allMatches(latin1.decode(batch)).length,
          width == StatblockPrintWidth.narrow
              ? pageCount
              : pageCount +
                    RegExp(
                      r'/Type\s*/Page\b',
                    ).allMatches(latin1.decode(shortForLayout)).length,
          reason: '${style.name} ${width.name}',
        );
        expect(
          RegExp(r'\bBT\b').allMatches(_pdfPageContent(batch)).length,
          textRuns +
              RegExp(
                r'\bBT\b',
              ).allMatches(_pdfPageContent(shortForLayout)).length,
          reason: '${style.name} ${width.name}',
        );
      }
    }
  });

  testWidgets('shows the Print action in the statblock button row', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: CreatureStatBlock(creature: _creature)),
      ),
    );

    final printButton = find.widgetWithText(ElevatedButton, 'Print');
    expect(printButton, findsOneWidget);
    expect(tester.widget<ElevatedButton>(printButton).onPressed, isNotNull);
  });

  testWidgets('can disable the Print action', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CreatureStatBlock(creature: _creature, printEnabled: false),
        ),
      ),
    );

    final printButton = find.widgetWithText(ElevatedButton, 'Print');
    expect(printButton, findsOneWidget);
    expect(tester.widget<ElevatedButton>(printButton).onPressed, isNull);
  });
}

void _expectPageOrnaments(
  List<int> pdf,
  PdfPageFormat format,
  StatblockPrintWidth width,
  StatblockPrintStyle style,
) {
  final expectedWidth = switch (width) {
    StatblockPrintWidth.narrow => (format.width - 96) / 3,
    StatblockPrintWidth.full => format.width - 72,
  };
  final color = style == StatblockPrintStyle.gmdexPrintFriendly
      ? PdfColor.fromInt(AppColors.print.toARGB32())
      : PdfColors.black;
  final expectedColor = [color.red, color.green, color.blue];
  final reason = '${format.width} ${width.name} ${style.name}';
  final streams = _pdfStreams(
    pdf,
  ).where((stream) => RegExp(r'\bBT\b').hasMatch(stream)).toList();
  expect(
    streams.length,
    RegExp(r'/Type\s*/Page\b').allMatches(latin1.decode(pdf)).length,
    reason: reason,
  );
  final content = streams.join('\n');
  final scale = width == StatblockPrintWidth.narrow ? 1.0 : 3.0;
  for (final (svgHeight, straightStart, straightEnd, isTop) in [
    (12.211001, 16.93, 184.32, true),
    (8.2110005, 19.06, 174.32, false),
  ]) {
    final expectedHeight = svgHeight * scale;
    final slices = _ornamentSliceMatches(content, isTop: isTop);
    expect(slices, hasLength(3), reason: reason);
    final origins = _ornaments(content, isTop: isTop);
    expect(origins, hasLength(1), reason: reason);
    final origin = origins.single;
    final middle = slices[0];
    final left = slices[1];
    final right = slices[2];
    expect(double.parse(origin[1]!), closeTo(36, 0.01), reason: reason);
    if (isTop) {
      expect(
        double.parse(origin[2]!),
        closeTo(format.height - 36 - expectedHeight, 0.01),
        reason: reason,
      );
    } else {
      final textMatches = RegExp(
        r'[-0-9.]+ ([-0-9.]+) Td \[',
      ).allMatches(content.substring(0, middle.start));
      expect(textMatches, isNotEmpty, reason: reason);
      final lastTextY = double.parse(textMatches.last[1]!);
      final gap = lastTextY - (double.parse(origin[2]!) + expectedHeight);
      expect(gap, inInclusiveRange(0, 20), reason: reason);
    }
    // End caps keep a fixed scale, so only the middle absorbs width changes.
    for (final cap in [left, right]) {
      expect(double.parse(cap[5]!), closeTo(scale, 0.00001), reason: reason);
    }
    for (final slice in slices) {
      expect(
        double.parse(slice[4]!),
        closeTo(expectedHeight, 0.01),
        reason: reason,
      );
      expect(double.parse(slice[6]!), closeTo(-scale, 0.00001), reason: reason);
      for (var index = 0; index < expectedColor.length; index++) {
        expect(
          double.parse(slice[index + 7]!),
          closeTo(expectedColor[index], 0.00001),
          reason: reason,
        );
      }
    }
    final overlap = 0.5 * scale;
    final totalWidth =
        double.parse(left[3]!) +
        double.parse(middle[3]!) +
        double.parse(right[3]!) -
        2 * overlap;
    expect(totalWidth, closeTo(expectedWidth, 0.01), reason: reason);
    expect(
      double.parse(middle[5]!),
      closeTo(
        double.parse(middle[3]!) / (straightEnd - straightStart),
        0.00001,
      ),
      reason: reason,
    );
  }
}

List<RegExpMatch> _ornamentSliceMatches(String content, {required bool isTop}) {
  final point = isTop ? r'195\.66676 81\.58636' : r'179\.30948 79\.81307';
  return RegExp(
    r'1 0 0 1 ([-0-9.]+) ([-0-9.]+) cm q 0 0 ([0-9.]+) ([0-9.]+) re W n '
    r'([0-9.]+) 0 -?0 (-?[0-9.]+) [-0-9.]+ [-0-9.]+ cm q q q '
    r'([0-9.]+) ([0-9.]+) ([0-9.]+) rg '
    '$point m',
  ).allMatches(content).toList();
}

// Each ornament is drawn as middle, left cap, right cap, all offset from the
// ornament's own origin, which is returned as [_, x, y] per ornament.
List<List<String?>> _ornaments(String content, {required bool isTop}) {
  final point = isTop ? r'195\.66676 81\.58636' : r'179\.30948 79\.81307';
  final origins = RegExp(
    r'q 1 0 0 1 ([-0-9.]+) ([-0-9.]+) cm '
    r'q 1 0 0 1 0 0 cm q 1 0 0 1 0 0 cm q 1 0 0 1 0 0 cm '
    r'0 0 [0-9.]+ [0-9.]+ re W n '
    r'q 1 0 0 1 [-0-9.]+ [-0-9.]+ cm q 0 0 [0-9.]+ [0-9.]+ re W n '
    r'[0-9.]+ 0 -?0 -?[0-9.]+ [-0-9.]+ [-0-9.]+ cm q q q '
    '[0-9.]+ [0-9.]+ [0-9.]+ rg $point m',
  ).allMatches(content);
  return [
    for (final match in origins) [null, match[1], match[2]],
  ];
}


String _pdfPageContent(List<int> pdf) => _pdfStreams(pdf).join('\n');

Iterable<String> _pdfStreams(List<int> pdf) {
  final raw = latin1.decode(pdf);
  final streams = RegExp(
    r'<<[^>]*\/Filter\s*\/FlateDecode[^>]*\/Length\s+(\d+)[^>]*>>\s*stream\r?\n',
  ).allMatches(raw);
  return streams.map((match) {
    final length = int.parse(match[1]!);
    final bytes = pdf.sublist(match.end, match.end + length);
    return latin1.decode(zlib.decode(bytes));
  });
}

const _creature = Creature(
  name: 'Test Dragon — Écho',
  size: 'Huge',
  type: 'dragon',
  alignment: 'chaotic good',
  armorClass: CreatureArmorClass(ac: 18, type: 'natural armor'),
  hitPoints: 200,
  hitPointFormula: '16d12 + 96',
  challengeRating: CreatureCR(cr: '10'),
  speed: CreatureSpeed(walk: 40, fly: 80),
  abilityScores: CreatureAbilityScores(
    strength: 23,
    strengthModifier: 6,
    dexterity: 10,
    dexterityModifier: 0,
    constitution: 21,
    constitutionModifier: 5,
    intelligence: 14,
    intelligenceModifier: 2,
    wisdom: 13,
    wisdomModifier: 1,
    charisma: 19,
    charismaModifier: 4,
  ),
  savingThrows: CreatureSavingThrows(
    strength: 10,
    dexterity: null,
    constitution: 9,
    intelligence: null,
    wisdom: 6,
    charisma: 9,
  ),
  traits: [CreatureTrait(name: 'Legendary Resistance', description: 'A test.')],
  spellCasting: CreatureSpellcasting(
    name: 'Spellcasting',
    headerEntries: 'The dragon is a 10th-level spellcaster.',
    ability: 'Charisma',
    spells: {
      0: SpellLevel(spells: ['light']),
      1: SpellLevel(slots: 2, spells: ['shield', 'detect magic']),
    },
    innateSpell: {
      'will': ['mage hand'],
    },
  ),
  actions: [
    CreatureAction(
      name: 'Bite',
      description: 'Melee Weapon Attack: +10 to hit.',
      type: ActionType.action,
    ),
  ],
  regionalEffect: CreatureRegionalEffect(
    blurb: 'The area is changed by the dragon.',
    bulletPoints: ['A nearby effect.'],
    blurbEnd: 'The effect fades when the dragon leaves.',
  ),
);
