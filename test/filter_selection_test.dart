import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gmdex/components/creature_card.dart';
import 'package:gmdex/components/spell_card.dart';
import 'package:gmdex/database/database.dart';
import 'package:gmdex/database/database_initialize.dart';
import 'package:gmdex/pages/combat_page.dart';
import 'package:gmdex/pages/creatures_page.dart';
import 'package:gmdex/pages/spells_page.dart';
import 'package:gmdex/models/statblock_print_style.dart';
import 'package:gmdex/theme/apptheme.dart';
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';
import 'package:printing/src/interface.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    setDatabaseForTesting(AppDatabase(NativeDatabase.memory()));
    for (final (name, school) in [
      ('Alpha Spell', 'A'),
      ('Conjured Spell', 'C'),
      ('Evoked Spell', 'V'),
    ]) {
      await database
          .into(database.spells)
          .insert(
            SpellsCompanion.insert(
              name: name,
              source: 'Test',
              level: 1,
              school: school,
              data: name == 'Evoked Spell' ? '{}' : '{"meta":{"ritual":true}}',
            ),
          );
    }
    for (final (name, type, size) in [
      ('Alpha Beast', 'Beast', 'Medium'),
      ('Beta Dragon', 'Dragon (red)', 'Medium'),
      ('Gamma Fiend', 'Fiend', 'Large'),
      ('Small Beast', 'Beast', 'Small'),
    ]) {
      await database
          .into(database.creatures)
          .insert(
            CreaturesCompanion.insert(
              name: name,
              type: Value(type),
              size: Value(size),
              source: const Value('Test'),
            ),
          );
    }
  });

  tearDownAll(() async {
    await database.close();
  });

  testWidgets('mobile creature details and selection drawers use 80% width', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaterialApp(home: BrowseCreatureWidget()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Alpha Beast').first);
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(Drawer)).width, 320);

    await tester.tapAt(const Offset(10, 450));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Select mode'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Review selected creatures'));
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(Drawer)).width, 320);
  }, variant: TargetPlatformVariant({TargetPlatform.android}));

  testWidgets('spell schools support multiple selections, cancel and clear', (
    tester,
  ) async {
    final theme = AppTheme.dark();
    await tester.pumpWidget(
      MaterialApp(theme: theme, home: const BrowseSpellsWidget()),
    );
    await tester.pumpAndSettle();
    expect(
      _spellNames(tester),
      containsAll(['Alpha Spell', 'Conjured Spell', 'Evoked Spell']),
    );

    await tester.tap(find.byTooltip('Filters'));
    await tester.pumpAndSettle();
    final dialog = find.byType(AlertDialog);
    final title = find.descendant(of: dialog, matching: find.text('Filters'));
    expect(
      DefaultTextStyle.of(tester.element(title)).style,
      theme.dialogTheme.titleTextStyle,
    );
    for (final label in ['Clear', 'Cancel', 'Apply']) {
      final action = find.descendant(of: dialog, matching: find.text(label));
      expect(
        tester.widget<Text>(action).style,
        Theme.of(tester.element(action)).textTheme.bodyLarge,
      );
    }
    await _tapChip(tester, 'Abjuration');
    await _tapChip(tester, 'Conjuration');
    await tester.tap(find.text('Apply'));
    await tester.pumpAndSettle();
    expect(_spellNames(tester), containsAll(['Alpha Spell', 'Conjured Spell']));
    expect(_spellNames(tester), isNot(contains('Evoked Spell')));

    await tester.tap(find.byTooltip('Filters'));
    await tester.pumpAndSettle();
    await _tapChip(tester, 'Abjuration');
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(_spellNames(tester), contains('Alpha Spell'));

    await tester.tap(find.byTooltip('Filters'));
    await tester.pumpAndSettle();
    await _tapChip(tester, 'Abjuration');
    await tester.tap(find.text('Apply'));
    await tester.pumpAndSettle();
    expect(_spellNames(tester), contains('Conjured Spell'));
    expect(_spellNames(tester), isNot(contains('Alpha Spell')));

    await tester.tap(find.byTooltip('Filters'));
    await tester.pumpAndSettle();
    await _tapChip(tester, 'Conjuration');
    await tester.tap(find.text('Apply'));
    await tester.pumpAndSettle();
    expect(_spellNames(tester), containsAll(['Alpha Spell', 'Evoked Spell']));

    await tester.tap(find.byTooltip('Filters'));
    await tester.pumpAndSettle();
    await _tapChip(tester, 'Abjuration');
    await tester.tap(find.text('Apply'));
    await tester.pumpAndSettle();
    expect(_spellNames(tester), isNot(contains('Evoked Spell')));

    await tester.tap(find.byTooltip('Filters'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Clear'));
    await tester.tap(find.text('Apply'));
    await tester.pumpAndSettle();
    expect(_spellNames(tester), contains('Evoked Spell'));
  });

  testWidgets(
    'ritual filter combines with schools and supports cancel and clear',
    (tester) async {
      await tester.pumpWidget(const MaterialApp(home: BrowseSpellsWidget()));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Filters'));
      await tester.pumpAndSettle();
      await _tapChip(tester, 'Abjuration');
      await _tapRitualFilter(tester);
      await tester.tap(find.text('Apply'));
      await tester.pumpAndSettle();
      expect(_spellNames(tester), contains('Alpha Spell'));
      expect(_spellNames(tester), isNot(contains('Conjured Spell')));
      expect(_spellNames(tester), isNot(contains('Evoked Spell')));

      await tester.tap(find.byTooltip('Filters'));
      await tester.pumpAndSettle();
      await _tapRitualFilter(tester);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Filters'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<CheckboxListTile>(find.byType(CheckboxListTile)).value,
        isTrue,
      );
      await _tapChip(tester, 'Abjuration');
      await tester.tap(find.text('Apply'));
      await tester.pumpAndSettle();
      expect(
        _spellNames(tester),
        containsAll(['Alpha Spell', 'Conjured Spell']),
      );
      expect(_spellNames(tester), isNot(contains('Evoked Spell')));

      await tester.tap(find.byTooltip('Filters'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Clear'));
      await tester.tap(find.text('Apply'));
      await tester.pumpAndSettle();
      expect(_spellNames(tester), contains('Evoked Spell'));
    },
  );

  testWidgets('ritual filter reports invalid spell data and can be cleared', (
    tester,
  ) async {
    final id = await database
        .into(database.spells)
        .insert(
          SpellsCompanion.insert(
            name: 'Invalid Data',
            source: 'Test',
            level: 1,
            school: 'A',
            data: 'invalid',
          ),
        );
    addTearDown(() async {
      await (database.delete(
        database.spells,
      )..where((spell) => spell.id.equals(id))).go();
    });

    await tester.pumpWidget(const MaterialApp(home: BrowseSpellsWidget()));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Filters'));
    await tester.pumpAndSettle();
    await _tapRitualFilter(tester);
    await tester.tap(find.text('Apply'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Could not filter spells:'), findsOneWidget);

    await tester.tap(find.byTooltip('Filters'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Clear'));
    await tester.tap(find.text('Apply'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Could not filter spells:'), findsNothing);
    expect(_spellNames(tester), contains('Invalid Data'));
  });

  for (final (label, page, tooltip) in [
    ('bestiary', const BrowseCreatureWidget(), 'Filters'),
    ('encounter builder', const EncounterBuildPage(), 'Filter creatures'),
  ]) {
    testWidgets('$label supports multiple creature types', (tester) async {
      tester.view.physicalSize = const Size(1400, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(MaterialApp(home: page));
      await tester.pumpAndSettle();

      if (label == 'encounter builder') {
        await tester.tap(find.byTooltip('Bestiary'));
        await tester.pumpAndSettle();
      }
      await tester.tap(find.byTooltip(tooltip).first);
      await tester.pumpAndSettle();
      await _tapChip(tester, 'Beast');
      await _tapChip(tester, 'Dragon');
      await tester.tap(find.text('Apply'));
      await tester.pumpAndSettle();
      expect(
        _creatureNames(tester),
        containsAll(['Alpha Beast', 'Beta Dragon']),
      );
      expect(_creatureNames(tester), isNot(contains('Gamma Fiend')));

      await tester.tap(find.byTooltip(tooltip).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('All').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Medium').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Apply'));
      await tester.pumpAndSettle();
      expect(
        _creatureNames(tester),
        containsAll(['Alpha Beast', 'Beta Dragon']),
      );
      expect(_creatureNames(tester), isNot(contains('Small Beast')));

      await tester.tap(find.byTooltip(tooltip).first);
      await tester.pumpAndSettle();
      await _tapChip(tester, 'Beast');
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(_creatureNames(tester), contains('Alpha Beast'));

      await tester.tap(find.byTooltip(tooltip).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Clear'));
      await tester.tap(find.text('Apply'));
      await tester.pumpAndSettle();
      expect(_creatureNames(tester), contains('Gamma Fiend'));
    });
  }

  testWidgets('batch selection survives search and filters and can be cleared', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final oldPlatform = PrintingPlatform.instance;
    final printing = _TestPrintingPlatform();
    PrintingPlatform.instance = printing;
    addTearDown(() => PrintingPlatform.instance = oldPlatform);
    final oldWidth = selectedStatblockPrintWidth.value;
    selectedStatblockPrintWidth.value = StatblockPrintWidth.narrow;
    addTearDown(() => selectedStatblockPrintWidth.value = oldWidth);
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const MaterialApp(home: BrowseCreatureWidget()));
    await tester.pumpAndSettle();

    await tester.tap(find.byType(Checkbox));
    await tester.pumpAndSettle();
    expect(tester.widget<Checkbox>(find.byType(Checkbox)).value, isTrue);
    expect(find.text('0 selected'), findsOneWidget);
    expect(
      tester
          .widget<ElevatedButton>(find.widgetWithText(ElevatedButton, 'Print'))
          .onPressed,
      isNull,
    );
    await tester.tap(find.text('Alpha Beast').first);
    await tester.tap(find.text('Beta Dragon').first);
    await tester.pumpAndSettle();
    expect(find.text('2 selected'), findsOneWidget);
    expect(
      tester
          .widgetList<CreatureCard>(find.byType(CreatureCard))
          .where((card) => card.name == 'Alpha Beast')
          .every((card) => card.selected),
      isTrue,
    );
    expect(
      tester
          .widget<ElevatedButton>(find.widgetWithText(ElevatedButton, 'Print'))
          .onPressed,
      isNotNull,
    );

    await tester.enterText(find.byType(SearchBar), 'Gamma');
    await tester.pumpAndSettle();
    expect(find.text('2 selected'), findsOneWidget);
    expect(find.text('Alpha Beast'), findsOneWidget);
    await tester.enterText(find.byType(SearchBar), '');
    await tester.tap(find.byTooltip('Filters'));
    await tester.pumpAndSettle();
    await _tapChip(tester, 'Fiend');
    await tester.tap(find.text('Apply'));
    await tester.pumpAndSettle();
    expect(find.text('2 selected'), findsOneWidget);
    expect(find.text('Alpha Beast'), findsOneWidget);

    await tester.tap(find.widgetWithText(ElevatedButton, 'Print'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Letter'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('A4').last);
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.widgetWithText(ElevatedButton, 'Print'),
      ),
    );
    await tester.pumpAndSettle();
    expect(printing.calls, 1);
    expect(printing.printer?.url, 'test-printer');
    expect(printing.dynamicLayout, isFalse);
    expect(printing.usePrinterSettings, isFalse);
    expect(printing.name, 'Creature statblocks.pdf');
    expect(printing.pdf, isNotNull);
    final bytes = printing.pdf!;
    expect(
      RegExp(r'/Type\s*/Page\b').allMatches(latin1.decode(bytes)).length,
      1,
    );
    final raw = latin1.decode(bytes);
    final streams = RegExp(
      r'<<[^>]*\/Filter\s*\/FlateDecode[^>]*\/Length\s+(\d+)[^>]*>>\s*stream\r?\n',
    ).allMatches(raw);
    final content = streams
        .map((match) {
          final length = int.parse(match[1]!);
          return latin1.decode(
            zlib.decode(bytes.sublist(match.end, match.end + length)),
          );
        })
        .join('\n');
    final topOrnaments = RegExp(
      r'q 1 0 0 1 [-0-9.]+ [-0-9.]+ cm '
      r'q 1 0 0 1 0 0 cm q 1 0 0 1 0 0 cm q 1 0 0 1 0 0 cm '
      r'0 0 ([0-9.]+) [0-9.]+ re W n '
      r'q 1 0 0 1 [-0-9.]+ [-0-9.]+ cm q 0 0 [0-9.]+ [0-9.]+ re W n '
      r'[0-9.]+ 0 -?0 -?[0-9.]+ [-0-9.]+ [-0-9.]+ cm q q q '
      r'[0-9.]+ [0-9.]+ [0-9.]+ rg 195\.66676 81\.58636 m',
    ).allMatches(content);
    expect(topOrnaments, hasLength(2));
    for (final ornament in topOrnaments) {
      expect(
        double.parse(ornament[1]!),
        closeTo((PdfPageFormat.a4.width - 96) / 3, 0.01),
      );
    }

    await tester.tap(find.text('Clear'));
    await tester.pumpAndSettle();
    expect(find.text('0 selected'), findsOneWidget);
    await tester.tap(find.text('Gamma Fiend'));
    await tester.pumpAndSettle();
    expect(find.text('1 selected'), findsOneWidget);
    await tester.tap(find.byType(Checkbox));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(Checkbox));
    await tester.pumpAndSettle();
    expect(find.text('0 selected'), findsOneWidget);
    debugDefaultTargetPlatformOverride = null;
  });

  for (final platform in [
    TargetPlatform.android,
    TargetPlatform.iOS,
    TargetPlatform.linux,
    TargetPlatform.macOS,
  ]) {
    testWidgets(
      'single and batch printing use native dialog on ${platform.name}',
      (tester) async {
        debugDefaultTargetPlatformOverride = platform;
        addTearDown(() => debugDefaultTargetPlatformOverride = null);
        final oldPlatform = PrintingPlatform.instance;
        final printing = _TestPrintingPlatform()..deferLayout = true;
        PrintingPlatform.instance = printing;
        addTearDown(() => PrintingPlatform.instance = oldPlatform);
        tester.view.physicalSize = const Size(400, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          const MaterialApp(home: BrowseCreatureWidget()),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Alpha Beast').first);
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(ElevatedButton, 'Print'));
        await tester.pumpAndSettle();
        expect(printing.calls, 1);
        expect(printing.listCalls, 0);
        expect(printing.printer, isNull);
        expect(printing.dynamicLayout, isTrue);
        expect(printing.name, 'Alpha Beast.pdf');
        expect(printing.onLayout, isNotNull);

        await tester.tapAt(const Offset(10, 450));
        await tester.pumpAndSettle();
        await tester.tap(find.bySemanticsLabel('Select mode'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Alpha Beast').first);
        await tester.tap(find.text('Beta Dragon').first);
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Review selected creatures'));
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(ElevatedButton, 'Print'));
        await tester.pumpAndSettle();
        expect(printing.calls, 2);
        expect(printing.listCalls, 0);
        expect(printing.printer, isNull);
        expect(printing.name, 'Creature statblocks.pdf');
        expect(printing.onLayout, isNotNull);
        debugDefaultTargetPlatformOverride = null;
      },
    );
  }

  testWidgets('narrow screens review and remove selected creatures', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const MaterialApp(home: BrowseCreatureWidget()));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(Checkbox));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Alpha Beast'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Review selected creatures'));
    await tester.pumpAndSettle();
    expect(find.text('1 selected'), findsOneWidget);
    expect(find.widgetWithText(ElevatedButton, 'Print'), findsOneWidget);
    await tester.tap(find.text('Alpha Beast').last);
    await tester.pumpAndSettle();
    expect(find.text('0 selected'), findsOneWidget);
    expect(
      tester
          .widget<ElevatedButton>(find.widgetWithText(ElevatedButton, 'Print'))
          .onPressed,
      isNull,
    );
  });
}

Future<void> _tapChip(WidgetTester tester, String label) async {
  await tester.tap(
    find.ancestor(of: find.text(label), matching: find.byType(FilterChip)),
  );
  await tester.pumpAndSettle();
}

Future<void> _tapRitualFilter(WidgetTester tester) async {
  final checkbox = find.byType(CheckboxListTile);
  await tester.ensureVisible(checkbox);
  await tester.pumpAndSettle();
  await tester.tap(checkbox);
  await tester.pumpAndSettle();
}

Iterable<String> _spellNames(WidgetTester tester) => tester
    .widgetList<SpellCard>(find.byType(SpellCard))
    .map((card) => card.name);

Iterable<String> _creatureNames(WidgetTester tester) => tester
    .widgetList<CreatureCard>(find.byType(CreatureCard))
    .map((card) => card.name);

class _TestPrintingPlatform extends PrintingPlatform {
  int calls = 0;
  int listCalls = 0;
  String? name;
  Uint8List? pdf;
  Printer? printer;
  bool? dynamicLayout;
  bool? usePrinterSettings;
  bool deferLayout = false;
  LayoutCallback? onLayout;

  @override
  Future<List<Printer>> listPrinters() async {
    listCalls++;
    return [const Printer(url: 'test-printer', name: 'Test printer')];
  }

  @override
  Future<bool> layoutPdf(
    Printer? printer,
    LayoutCallback onLayout,
    String name,
    PdfPageFormat format,
    bool dynamicLayout,
    bool usePrinterSettings,
    OutputType outputType,
    bool forceCustomPrintPaper,
    bool windowsModernDialog,
  ) async {
    calls++;
    this.name = name;
    this.printer = printer;
    this.dynamicLayout = dynamicLayout;
    this.usePrinterSettings = usePrinterSettings;
    this.onLayout = onLayout;
    if (!deferLayout) pdf = await onLayout(format);
    return true;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
