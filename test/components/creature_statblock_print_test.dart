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

  test('batch printing starts each creature on a new page', () async {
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
        expect(pages(batch), pages(single) * 2);
        expect(runs(batch), runs(single) * 2);
      }
    }
    expect(
      () => buildCreatureStatblocksPdf([], PdfPageFormat.a4),
      throwsArgumentError,
    );
  });

  test(
    'SVG dividers scale proportionally to the selected width and use the print color',
    () async {
      for (final format in [
        PdfPageFormat.a4,
        PdfPageFormat.letter,
        PdfPageFormat.letter.landscape,
      ]) {
        for (final width in StatblockPrintWidth.values) {
          final expectedWidth = switch (width) {
            StatblockPrintWidth.narrow => format.width / 3,
            StatblockPrintWidth.half => format.width / 2,
            StatblockPrintWidth.full => format.width - 72,
          };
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
              r'([0-9.]+) ([0-9.]+) ([0-9.]+) rg 22\.46948 83\.61566 m',
            ).allMatches(_pdfPageContent(pdf));
            final color = style == StatblockPrintStyle.blackAndWhite
                ? PdfColors.black
                : PdfColor.fromInt(AppColors.print.toARGB32());
            final expectedColor = [color.red, color.green, color.blue];
            final reason = '${format.width} ${width.name} ${style.name}';
            expect(dividers, hasLength(8), reason: reason);
            for (final divider in dividers) {
              expect(
                double.parse(divider[1]!),
                closeTo(expectedWidth, 0.01),
                reason: reason,
              );
              expect(
                double.parse(divider[2]!),
                closeTo(expectedWidth * 6.211 / 181.907, 0.01),
                reason: reason,
              );
              expect(
                double.parse(divider[3]!),
                closeTo(expectedWidth / 181.907, 0.00001),
                reason: reason,
              );
              expect(
                double.parse(divider[4]!),
                closeTo(-expectedWidth / 181.907, 0.00001),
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
          }
        }
      }
    },
  );

  test('page ornaments repeat on continuation and batch pages', () async {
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
          greaterThanOrEqualTo(3),
        );
        _expectPageOrnaments(pdf, PdfPageFormat.a4, width, style);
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
      expect(await fontSizes(StatblockPrintWidth.half), fullSizes);
      expect(
        await fontSizes(StatblockPrintWidth.narrow),
        fullSizes.map((size) => size - 2).toSet(),
      );
    }
  });

  test(
    'uses the print color for headings and dividers except in black and white',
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
        expect(hasPrintColor('rg'), style != StatblockPrintStyle.blackAndWhite);
        expect(hasPrintColor('RG'), style != StatblockPrintStyle.blackAndWhite);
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
          pageCount +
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
    StatblockPrintWidth.narrow => format.width / 3,
    StatblockPrintWidth.half => format.width / 2,
    StatblockPrintWidth.full => format.width - 72,
  };
  final color = style == StatblockPrintStyle.blackAndWhite
      ? PdfColors.black
      : PdfColor.fromInt(AppColors.print.toARGB32());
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
  for (final stream in streams) {
    for (final (point, svgWidth, svgHeight, isTop) in [
      (r'15\.67536 79\.94573', 187.907, 12.211001, true),
      (r'179\.30948 79\.81307', 177.907, 8.2110005, false),
    ]) {
      final expectedHeight = expectedWidth * svgHeight / svgWidth;
      final expectedY = isTop ? format.height - 36 - expectedHeight : 36.0;
      final matches = RegExp(
        r'1 0 0 1 ([-0-9.]+) ([-0-9.]+) cm q 0 0 ([0-9.]+) ([0-9.]+) re W n '
        r'([0-9.]+) 0 -?0 (-?[0-9.]+) [-0-9.]+ [-0-9.]+ cm q q q '
        r'([0-9.]+) ([0-9.]+) ([0-9.]+) rg '
        '$point m',
      ).allMatches(stream);
      expect(matches, hasLength(1), reason: reason);
      final match = matches.single;
      expect(double.parse(match[1]!), closeTo(36, 0.01), reason: reason);
      expect(double.parse(match[2]!), closeTo(expectedY, 0.01), reason: reason);
      expect(
        double.parse(match[3]!),
        closeTo(expectedWidth, 0.01),
        reason: reason,
      );
      expect(
        double.parse(match[4]!),
        closeTo(expectedHeight, 0.01),
        reason: reason,
      );
      expect(
        double.parse(match[5]!),
        closeTo(expectedWidth / svgWidth, 0.00001),
        reason: reason,
      );
      expect(
        double.parse(match[6]!),
        closeTo(-expectedWidth / svgWidth, 0.00001),
        reason: reason,
      );
      for (var index = 0; index < expectedColor.length; index++) {
        expect(
          double.parse(match[index + 7]!),
          closeTo(expectedColor[index], 0.00001),
          reason: reason,
        );
      }
    }
  }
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
