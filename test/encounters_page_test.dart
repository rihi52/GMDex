import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gmdex/database/database.dart';
import 'package:gmdex/database/database_initialize.dart';
import 'package:gmdex/pages/combat_page.dart';
import 'package:gmdex/pages/combat_run_page.dart';
import 'package:gmdex/pages/encounters_page.dart';
import 'package:gmdex/theme/apptheme.dart';

void main() {
  late AppDatabase db;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    setDatabaseForTesting(db);
  });

  tearDown(() async {
    await db.close();
  });

  testWidgets(
    'completed encounter opens read-only but its copy is editable',
    (tester) async {
      tester.view.physicalSize = const Size(1600, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await db
          .into(db.encounters)
          .insert(
            EncountersCompanion.insert(
              name: 'Finished encounter',
              notes: '',
              isComplete: const Value(true),
            ),
          );
      await tester.pumpWidget(
        const MaterialApp(home: BrowseEncountersWidget(completed: true)),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Finished encounter'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('View'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<RunCombatPage>(find.byType(RunCombatPage)).readOnly,
        isTrue,
      );
      expect(find.text('Save & Exit'), findsNothing);
      expect(find.byTooltip('Back'), findsOneWidget);

      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Copy'));
      await tester.pumpAndSettle();
      final copy = tester.widget<EncounterBuildPage>(
        find.byType(EncounterBuildPage),
      );
      expect(copy.isCopy, isTrue);
      expect(
        tester
            .widget<ElevatedButton>(find.widgetWithText(ElevatedButton, 'Save'))
            .onPressed,
        isNotNull,
      );
    },
    variant: TargetPlatformVariant({TargetPlatform.windows}),
  );

  testWidgets('lists creatures and quantities in encounter details', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final encounterId = await db
        .into(db.encounters)
        .insert(EncountersCompanion.insert(name: 'Goblin ambush', notes: ''));
    final goblinId = await db
        .into(db.creatures)
        .insert(CreaturesCompanion.insert(name: 'Goblin'));
    final wolfId = await db
        .into(db.creatures)
        .insert(CreaturesCompanion.insert(name: 'Wolf'));

    for (final creatureId in [goblinId, goblinId, wolfId]) {
      await db
          .into(db.encounterCreatures)
          .insert(
            EncounterCreaturesCompanion.insert(
              encounterId: encounterId,
              creatureId: creatureId,
              initiative: 0,
              currentHitpoints: 1,
              nameOverride: const Value.absent(),
              isAlly: Value(creatureId == wolfId),
            ),
          );
    }

    await tester.pumpWidget(const MaterialApp(home: BrowseEncountersWidget()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Goblin ambush'));
    await tester.pumpAndSettle();

    expect(find.text('Goblin (2), Wolf (1)'), findsOneWidget);
    expect(find.text('No players'), findsOneWidget);

    final creatureList = tester.widget<RichText>(
      find.byWidgetPredicate(
        (widget) =>
            widget is RichText &&
            widget.text.toPlainText() == 'Goblin (2), Wolf (1)',
      ),
    );
    final creatureSpans = <TextSpan>[];
    void collectTextSpans(InlineSpan span) {
      if (span is TextSpan) {
        if (span.text != null) creatureSpans.add(span);
        for (final child in span.children ?? const <InlineSpan>[]) {
          collectTextSpans(child);
        }
      }
    }

    collectTextSpans(creatureList.text);
    expect(
      creatureSpans.singleWhere((span) => span.text == 'Wolf (1)').style?.color,
      AppColors.primary,
    );
  });

  testWidgets('lists players and their quantities in encounter details', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final encounterId = await db
        .into(db.encounters)
        .insert(EncountersCompanion.insert(name: 'Party encounter', notes: ''));
    final aryaId = await db
        .into(db.players)
        .insert(PlayersCompanion.insert(pName: 'Arya', pClass: 'Rogue'));
    final borinId = await db
        .into(db.players)
        .insert(PlayersCompanion.insert(pName: 'Borin', pClass: 'Fighter'));

    await db
        .into(db.encounterPlayers)
        .insert(
          EncounterPlayersCompanion.insert(
            encounterId: encounterId,
            playerId: borinId,
            initiative: 0,
            quantity: 1,
          ),
        );
    await db
        .into(db.encounterPlayers)
        .insert(
          EncounterPlayersCompanion.insert(
            encounterId: encounterId,
            playerId: aryaId,
            initiative: 0,
            quantity: 2,
          ),
        );

    await tester.pumpWidget(const MaterialApp(home: BrowseEncountersWidget()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Party encounter'));
    await tester.pumpAndSettle();

    expect(find.text('Players: 3'), findsOneWidget);
    expect(find.text('Arya, Borin'), findsOneWidget);
  });
}
