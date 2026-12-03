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

  test('width settings use the selected paper width', () async {
    for (final format in [
      PdfPageFormat.a4,
      PdfPageFormat.letter,
      PdfPageFormat.letter.landscape,
    ]) {
      for (final width in StatblockPrintWidth.values) {
        final pdf = await buildCreatureStatblockPdf(
          _creature,
          format,
          width: width,
        );
        final content = _pdfPageContent(pdf);
        final rectangles = RegExp(
          r'[-0-9.]+ [-0-9.]+ ([0-9.]+) 1 re\b',
        ).allMatches(content);
        final expectedWidth = switch (width) {
          StatblockPrintWidth.narrow => format.width / 3,
          StatblockPrintWidth.half => format.width / 2,
          StatblockPrintWidth.full => format.width - 72,
        };
        expect(
          rectangles.any(
            (match) => (double.parse(match[1]!) - expectedWidth).abs() < 0.01,
          ),
          isTrue,
          reason: '${format.width} ${width.name}: $expectedWidth',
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

String _pdfPageContent(List<int> pdf) {
  final raw = latin1.decode(pdf);
  final streams = RegExp(
    r'<<[^>]*\/Filter\s*\/FlateDecode[^>]*\/Length\s+(\d+)[^>]*>>\s*stream\r?\n',
  ).allMatches(raw);
  return streams
      .map((match) {
        final length = int.parse(match[1]!);
        final bytes = pdf.sublist(match.end, match.end + length);
        return latin1.decode(zlib.decode(bytes));
      })
      .join('\n');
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
