import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gmdex/database/database.dart';
import 'package:gmdex/database/database_initialize.dart';
import 'package:gmdex/models/combat.dart';
import 'package:gmdex/pages/combat_page.dart';
import 'package:gmdex/pages/settings.dart';

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    setDatabaseForTesting(db);
  });

  tearDown(() async => db.close());

  for (final (initialWidth, returnWidth) in [
    (600.0, 1400.0),
    (1400.0, 600.0),
  ]) {
    testWidgets('keeps edited name after Settings and layout change '
        'from $initialWidth to $returnWidth', (tester) async {
      tester.view.physicalSize = Size(initialWidth, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const EncounterBuildPage(),
                ),
              ),
              child: const Text('Open builder'),
            ),
          ),
          routes: {'/settings': (_) => const SettingsPage()},
        ),
      );
      await tester.tap(find.text('Open builder'));
      await tester.pumpAndSettle();
      await tester.enterText(_nameField(), 'Bridge battle');
      await tester.tap(find.byTooltip('Open menu'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Settings'));
      await tester.pumpAndSettle();
      Navigator.of(tester.element(find.byType(SettingsPage))).pop();
      await tester.pumpAndSettle();
      expect(_name(tester), 'Bridge battle');

      await tester.tap(find.byTooltip('Open menu'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Settings'));
      await tester.pumpAndSettle();
      tester.view.physicalSize = Size(returnWidth, 1000);
      await tester.pumpAndSettle();
      Navigator.of(tester.element(find.byType(SettingsPage))).pop();
      await tester.pumpAndSettle();
      expect(_name(tester), 'Bridge battle');
      await _saveEncounter(tester);
      expect(
        (await db.select(db.encounters).getSingle()).name,
        'Bridge battle',
      );
    }, variant: TargetPlatformVariant.desktop());
  }

  for (final width in [600.0, 1050.0, 1400.0]) {
    testWidgets(
      'builder navigation menu works at desktop width $width',
      (tester) async {
        tester.view.physicalSize = Size(width, 1000);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          MaterialApp(
            home: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const EncounterBuildPage(),
                  ),
                ),
                child: const Text('Open builder'),
              ),
            ),
            routes: {
              '/settings': (_) =>
                  const Scaffold(body: Text('Settings destination')),
            },
          ),
        );
        await tester.tap(find.text('Open builder'));
        await tester.pumpAndSettle();
        expect(find.byTooltip('Open menu'), findsOneWidget);
        expect(find.byType(BackButton), findsNothing);
        await tester.enterText(_nameField(), 'Unsaved name');

        await tester.tap(find.byTooltip('Open menu'));
        await tester.pumpAndSettle();
        expect(find.text('Return'), findsOneWidget);
        expect(find.text('Settings'), findsOneWidget);
        await tester.tap(find.text('Settings'));
        await tester.pumpAndSettle();
        expect(find.text('Settings destination'), findsOneWidget);
        Navigator.of(tester.element(find.text('Settings destination'))).pop();
        await tester.pumpAndSettle();
        expect(_name(tester), 'Unsaved name');

        await tester.tap(find.byTooltip('Open menu'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Return'));
        await tester.pumpAndSettle();
        expect(find.text('Exit without saving?'), findsOneWidget);
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
        expect(_name(tester), 'Unsaved name');

        await tester.tap(find.byTooltip('Open menu'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Return'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Exit without saving'));
        await tester.pumpAndSettle();
        expect(find.text('Open builder'), findsOneWidget);
        expect(find.byType(EncounterBuildPage), findsNothing);
      },
      variant: TargetPlatformVariant.desktop(),
    );
  }

  testWidgets('generated encounter names do not count as unsaved edits', (
    tester,
  ) async {
    await db
        .into(db.encounters)
        .insert(EncountersCompanion.insert(name: 'Encounter 1', notes: ''));
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => ElevatedButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const EncounterBuildPage(),
              ),
            ),
            child: const Text('Create'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();
    expect(_name(tester), 'Encounter 2');
    await tester.tap(find.byTooltip('Open menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Return'));
    await tester.pumpAndSettle();
    expect(find.text('Create'), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);
  });

  for (final width in [600.0, 1400.0]) {
    testWidgets(
      'new encounters use the next available name at width $width',
      (tester) async {
        tester.view.physicalSize = Size(width, 1000);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          MaterialApp(
            home: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const EncounterBuildPage(),
                  ),
                ),
                child: const Text('Create'),
              ),
            ),
          ),
        );

        for (var number = 1; number <= 2; number++) {
          await tester.tap(find.text('Create'));
          await tester.pumpAndSettle();
          expect(_name(tester), 'Encounter $number');
          await _saveEncounter(tester);
        }

        expect((await db.select(db.encounters).get()).map((row) => row.name), [
          'Encounter 1',
          'Encounter 2',
        ]);
        await tester.tap(find.text('Create'));
        await tester.pumpAndSettle();
        expect(_name(tester), 'Encounter 3');
      },
      variant: TargetPlatformVariant({
        TargetPlatform.android,
        TargetPlatform.windows,
      }),
    );
  }

  testWidgets('fills a numbering gap and allows a custom name', (tester) async {
    for (final name in ['Encounter 1', 'Encounter 3', 'Other']) {
      await db
          .into(db.encounters)
          .insert(EncountersCompanion.insert(name: name, notes: ''));
    }

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => ElevatedButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const EncounterBuildPage(),
              ),
            ),
            child: const Text('Create'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();
    expect(_name(tester), 'Encounter 2');
    await tester.enterText(_nameField(), 'Bridge battle');
    await _saveEncounter(tester);
    expect(
      (await db.select(db.encounters).get()).map((row) => row.name),
      contains('Bridge battle'),
    );
  });

  testWidgets('editing and copying preserve their existing names', (
    tester,
  ) async {
    final encounter = Encounter(
      name: 'Existing battle',
      currentTurnIndex: 0,
      combatants: [],
    );
    await tester.pumpWidget(
      MaterialApp(
        home: EncounterBuildPage(
          key: const ValueKey('edit'),
          encounter: encounter,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(_name(tester), 'Existing battle');

    await tester.pumpWidget(
      MaterialApp(
        home: EncounterBuildPage(
          key: const ValueKey('copy'),
          encounter: encounter,
          isCopy: true,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(_name(tester), 'Existing battle (Copy)');
  });
}

Finder _nameField() => find.widgetWithText(TextFormField, 'Encounter Name');

Future<void> _saveEncounter(WidgetTester tester) async {
  final actions = find.byTooltip('Encounter actions');
  final saveIcon = find.byTooltip('Save Encounter');
  if (actions.evaluate().isNotEmpty) {
    await tester.tap(actions);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
  } else if (saveIcon.evaluate().isNotEmpty) {
    await tester.tap(saveIcon);
  } else {
    await tester.tap(find.widgetWithText(ElevatedButton, 'Save'));
  }
  await tester.pumpAndSettle();
}

String _name(WidgetTester tester) => tester
    .widget<EditableText>(
      find.descendant(of: _nameField(), matching: find.byType(EditableText)),
    )
    .controller
    .text;
