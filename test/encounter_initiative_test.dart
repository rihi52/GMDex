import 'dart:async';

import 'package:drift/drift.dart' show LazyDatabase, Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gmdex/components/combatant_card.dart';
import 'package:gmdex/components/creature_card.dart';
import 'package:gmdex/components/difficulty_calculator.dart';
import 'package:gmdex/database/database.dart';
import 'package:gmdex/database/database_initialize.dart';
import 'package:gmdex/database/encounter_writer.dart';
import 'package:gmdex/models/combat.dart';
import 'package:gmdex/models/difficulty_calculator_ruleset.dart';
import 'package:gmdex/pages/combat_page.dart';
import 'package:gmdex/pages/combat_run_page.dart';
import 'package:gmdex/pages/player_face_combat.dart';

void main() {
  late AppDatabase db;
  late List<int> playerIds;
  late int creatureId;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    setDatabaseForTesting(db);
    playerIds = [];
    for (var index = 0; index < 12; index++) {
      playerIds.add(
        await db
            .into(db.players)
            .insert(
              PlayersCompanion.insert(
                pName: 'Player $index',
                pClass: 'Fighter',
              ),
            ),
      );
    }
    creatureId = await db
        .into(db.creatures)
        .insert(
          CreaturesCompanion.insert(name: 'Goblin', hitPoints: const Value(10)),
        );
  });

  tearDown(() async {
    await db.close();
  });

  for (final layout in [
    (width: 400.0, platform: TargetPlatform.android, drawer: 320.0, menu: 320.0),
    (width: 700.0, platform: TargetPlatform.android, drawer: 560.0, menu: 560.0),
    (width: 600.0, platform: TargetPlatform.windows, drawer: 380.0, menu: 300.0),
  ]) {
    testWidgets(
      'builder drawers use the expected width at ${layout.width} on ${layout.platform}',
      (tester) async {
        tester.view.physicalSize = Size(layout.width, 1000);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          const MaterialApp(home: EncounterBuildPage()),
        );
        await tester.pumpAndSettle();

        for (final tooltip in ['Players', 'Bestiary']) {
          await tester.tap(find.byTooltip(tooltip));
          await tester.pumpAndSettle();
          expect(tester.getSize(find.byType(Drawer)).width, layout.drawer);
          await tester.tapAt(
            Offset(tooltip == 'Players' ? layout.width - 5 : 5, 500),
          );
          await tester.pumpAndSettle();
        }

        await tester.tap(find.byTooltip('Open menu'));
        await tester.pumpAndSettle();
        expect(tester.getSize(find.byType(Drawer)).width, layout.menu);
      },
      variant: TargetPlatformVariant({layout.platform}),
    );
  }

  testWidgets('builder menu uses its available width in a constrained layout', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const MaterialApp(
        home: Center(
          child: SizedBox(width: 400, child: EncounterBuildPage()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Open menu'));
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(Drawer)).width, 320);
  }, variant: TargetPlatformVariant({TargetPlatform.android}));

  for (final layout in [
    (width: 1600.0, platform: TargetPlatform.windows, name: 'wide'),
    (width: 600.0, platform: TargetPlatform.windows, name: 'narrow'),
    (width: 400.0, platform: TargetPlatform.android, name: 'mobile'),
  ]) {
    testWidgets(
      'completed runner remains read-only in ${layout.name}',
      (tester) async {
        tester.view.physicalSize = Size(
          layout.width,
          layout.name == 'mobile' ? 800 : 1000,
        );
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(
          () => selectedDifficultyCalculator.value =
              DifficultyCalculatorRuleset.dnd2014,
        );
        selectedDifficultyCalculator.value =
            DifficultyCalculatorRuleset.dnd2014;
        await (db.update(db.players)
              ..where((row) => row.pId.equals(playerIds[0])))
            .write(const PlayersCompanion(pLevel: Value(5)));
        await (db.update(
          db.creatures,
        )..where((row) => row.id.equals(creatureId))).write(
          const CreaturesCompanion(
            challengeRating: Value('1/4'),
            xpOverride: Value(75),
          ),
        );
        final id = await saveEncounter(
          db,
          Encounter(
            name: 'Completed runner',
            currentTurnIndex: 1,
            hasStarted: true,
            encounterNotes: 'Saved encounter notes',
            combatants: [
              _player(0, playerIds[0])..initiative = 20,
              Combatant(
                name: 'Enemy',
                isPlayer: false,
                maxHitPoints: 10,
                currentHitPoints: 3,
                initiative: 12,
                quantity: 2,
                creatureId: creatureId,
                isBlinded: true,
              ),
              Combatant(
                name: 'Ally',
                isPlayer: false,
                maxHitPoints: 10,
                initiative: 10,
                quantity: 1,
                creatureId: creatureId,
                isAlly: true,
              ),
            ],
          ),
        );
        await setEncounterComplete(db, id, true);
        final encounter = (await loadEncounter(db, id))!;
        final savedSnapshot = encounter.stateSnapshot;
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => ElevatedButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          RunCombatPage(encounter: encounter, readOnly: true),
                    ),
                  ),
                  child: const Text('Open completed'),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Open completed'));
        await tester.pumpAndSettle();

        final calculator = tester.widget<DifficultyCalculator>(
          find.byType(DifficultyCalculator),
        );
        expect(calculator.partyLevels, [5]);
        expect(calculator.monsterXp, [75, 75]);
        expect(calculator.monsterCr, [0.25, 0.25]);
        expect(calculator.ruleset, DifficultyCalculatorRuleset.dnd2014);
        selectedDifficultyCalculator.value =
            DifficultyCalculatorRuleset.fleeMortals;
        await tester.pump();
        expect(
          tester
              .widget<DifficultyCalculator>(find.byType(DifficultyCalculator))
              .ruleset,
          DifficultyCalculatorRuleset.fleeMortals,
        );
        expect(find.text('CR Budget'), findsOneWidget);
        for (final label in ['Previous', 'Next', 'Save & Exit', 'Exit']) {
          expect(find.text(label), findsNothing);
        }
        expect(find.byTooltip('Sort by initiative'), findsNothing);
        expect(find.byTooltip('Pop-out Player Initiative'), findsNothing);

        final enemy = find
            .byWidgetPredicate(
              (widget) =>
                  widget is RunCombatantCard &&
                  widget.combatant.name == 'Enemy',
            )
            .first;
        expect(tester.widget<RunCombatantCard>(enemy).readOnly, isTrue);
        for (final label in ['Init', 'HP']) {
          final field = find.descendant(
            of: enemy,
            matching: find.widgetWithText(TextFormField, label),
          );
          expect(
            tester
                .widget<EditableText>(
                  find.descendant(
                    of: field,
                    matching: find.byType(EditableText),
                  ),
                )
                .readOnly,
            isTrue,
          );
        }
        final name = find.descendant(
          of: enemy,
          matching: find.byKey(const ValueKey('combatant-name-field')),
        );
        if (layout.platform == TargetPlatform.windows) {
          expect(
            tester
                .widget<EditableText>(
                  find.descendant(
                    of: name,
                    matching: find.byType(EditableText),
                  ),
                )
                .readOnly,
            isTrue,
          );
        }
        final ally = find.descendant(
          of: enemy,
          matching: find.byKey(const ValueKey('combatant-ally-checkbox')),
        );
        expect(tester.widget<Checkbox>(ally).onChanged, isNull);
        final masked = find.descendant(
          of: enemy,
          matching: find.byKey(const ValueKey('combatant-masked-checkbox')),
        );
        if (layout.platform == TargetPlatform.windows) {
          expect(tester.widget<Checkbox>(masked).onChanged, isNull);
        }
        expect(
          tester
              .widget<TextField>(
                find.widgetWithText(TextField, 'Encounter Notes'),
              )
              .readOnly,
          isTrue,
        );
        await tester.ensureVisible(
          find.descendant(of: enemy, matching: find.text('Conditions')),
        );
        await tester.tap(
          find.descendant(of: enemy, matching: find.text('Conditions')),
        );
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<FilledButton>(
                find.descendant(
                  of: enemy,
                  matching: find.widgetWithText(FilledButton, 'Blinded'),
                ),
              )
              .onPressed,
          isNull,
        );
        final activeBefore = tester
            .widget<RunCombatantCard>(enemy)
            .isActiveTurn;
        expect(activeBefore, isTrue);
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.sendKeyEvent(LogicalKeyboardKey.space);
        await tester.pump();
        expect(
          tester.widget<RunCombatantCard>(enemy).isActiveTurn,
          activeBefore,
        );
        expect(encounter.stateSnapshot, savedSnapshot);

        await tester.tap(find.byTooltip('Back'));
        await tester.pumpAndSettle();
        expect(find.text('Open completed'), findsOneWidget);
        expect((await loadEncounter(db, id))!.stateSnapshot, savedSnapshot);
      },
      variant: TargetPlatformVariant({layout.platform}),
    );
  }

  for (final layout in [
    (width: 1600.0, platform: TargetPlatform.windows),
    (width: 600.0, platform: TargetPlatform.windows),
    (width: 400.0, platform: TargetPlatform.android),
  ]) {
    testWidgets(
      'participant notes are view-only at width ${layout.width}',
      (tester) async {
        tester.view.physicalSize = Size(layout.width, 1200);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await (db.update(db.players)
              ..where((row) => row.pId.equals(playerIds[0])))
            .write(const PlayersCompanion(pNotes: Value('Player notes')));
        await db
            .into(db.notes)
            .insert(
              NotesCompanion.insert(
                creatureId: creatureId,
                body: 'Creature notes',
              ),
            );

        await tester.pumpWidget(
          MaterialApp(
            home: RunCombatPage(
              readOnly: true,
              encounter: Encounter(
                name: 'Completed',
                currentTurnIndex: 0,
                combatants: [
                  _player(0, playerIds[0]),
                  Combatant(
                    name: 'Goblin',
                    isPlayer: false,
                    maxHitPoints: 10,
                    initiative: 12,
                    quantity: 1,
                    creatureId: creatureId,
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        for (final participant in [
          (name: 'Player 0', notes: 'Player notes'),
          (name: 'Goblin', notes: 'Creature notes'),
        ]) {
          final card = find.byWidgetPredicate(
            (widget) =>
                widget is RunCombatantCard &&
                widget.combatant.name == participant.name,
          );
          final name = find
              .descendant(of: card, matching: find.text(participant.name))
              .first;
          await tester.ensureVisible(name);
          await tester.tap(name);
          await tester.pumpAndSettle();
          if (layout.width > 1000) {
            await tester.tap(find.widgetWithText(ElevatedButton, 'Notes'));
          } else {
            await tester.tap(find.text('Notes'));
          }
          await tester.pumpAndSettle();
          final notes = find.widgetWithText(TextFormField, participant.notes);
          expect(
            tester
                .widget<EditableText>(
                  find.descendant(
                    of: notes,
                    matching: find.byType(EditableText),
                  ),
                )
                .readOnly,
            isTrue,
          );
          expect(find.widgetWithText(ElevatedButton, 'Save'), findsNothing);
          tester
              .state<ScaffoldState>(find.byType(Scaffold).first)
              .closeEndDrawer();
          await tester.pumpAndSettle();
        }
        expect(
          (await (db.select(
            db.players,
          )..where((row) => row.pId.equals(playerIds[0]))).getSingle()).pNotes,
          'Player notes',
        );
        expect(
          (await (db.select(
                db.notes,
              )..where((row) => row.creatureId.equals(creatureId))).getSingle())
              .body,
          'Creature notes',
        );
      },
      variant: TargetPlatformVariant({layout.platform}),
    );
  }

  testWidgets('completed runner does not replace player-facing combat', (
    tester,
  ) async {
    updatePlayerFacingCombat([
      const PlayerViewRow(
        name: 'Live encounter',
        initiative: 10,
        isActive: true,
      ),
    ]);
    addTearDown(() => updatePlayerFacingCombat(const []));
    await tester.pumpWidget(
      const MaterialApp(home: RunCombatPage(readOnly: true)),
    );
    await tester.pumpAndSettle();
    await tester.pumpWidget(const MaterialApp(home: PlayerFacingCombatPage()));
    await tester.pumpAndSettle();
    expect(find.text('Live encounter'), findsOneWidget);
  });

  testWidgets('completed runner reports difficulty loading errors', (
    tester,
  ) async {
    await db.close();
    await tester.pumpWidget(
      const MaterialApp(home: RunCombatPage(readOnly: true)),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Could not load difficulty:'), findsOneWidget);
    expect(find.byType(DifficultyCalculator), findsNothing);
  });

  for (final layout in [
    (width: 1600.0, platform: TargetPlatform.windows, name: 'wide'),
    (width: 600.0, platform: TargetPlatform.windows, name: 'narrow'),
    (width: 400.0, platform: TargetPlatform.android, name: 'mobile'),
  ]) {
    testWidgets(
      'builder difficulty scrolls in ${layout.name}',
      (tester) async {
        tester.view.physicalSize = Size(layout.width, 1000);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(
          () => selectedDifficultyCalculator.value =
              DifficultyCalculatorRuleset.dnd2014,
        );
        selectedDifficultyCalculator.value =
            DifficultyCalculatorRuleset.dnd2014;
        final textTheme = ThemeData.light().textTheme;
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData(
              textTheme: textTheme.copyWith(
                bodyLarge: textTheme.bodyLarge!.copyWith(
                  fontSize: layout.name == 'mobile' ? 20 : 26,
                ),
              ),
            ),
            home: const EncounterBuildPage(),
          ),
        );
        await tester.pumpAndSettle();

        for (final label in ['Encounter Name', 'Encounter Notes']) {
          final field = find.widgetWithText(TextFormField, label);
          expect(
            tester
                .widget<EditableText>(
                  find.descendant(
                    of: field,
                    matching: find.byType(EditableText),
                  ),
                )
                .readOnly,
            isFalse,
          );
        }
        if (layout.name == 'wide') {
          expect(
            tester
                .widget<ElevatedButton>(
                  find.widgetWithText(ElevatedButton, 'Save'),
                )
                .onPressed,
            isNotNull,
          );
        } else if (layout.name == 'narrow') {
          expect(
            tester
                .widget<IconButton>(
                  find.byWidgetPredicate(
                    (widget) =>
                        widget is IconButton &&
                        widget.tooltip == 'Save Encounter',
                  ),
                )
                .onPressed,
            isNotNull,
          );
        } else {
          await tester.tap(find.byTooltip('Encounter actions'));
          await tester.pumpAndSettle();
          final save = find.ancestor(
            of: find.text('Save'),
            matching: find.byType(PopupMenuItem<void>),
          );
          expect(tester.widget<PopupMenuItem<void>>(save).enabled, isTrue);
          tester.state<NavigatorState>(find.byType(Navigator).first).pop();
          await tester.pumpAndSettle();
        }

        for (final ruleset in DifficultyCalculatorRuleset.values) {
          selectedDifficultyCalculator.value = ruleset;
          await tester.pumpAndSettle();
          final calculator = find.byType(DifficultyCalculator);
          final scrollView = find
              .ancestor(
                of: calculator,
                matching: find.byType(SingleChildScrollView),
              )
              .first;
          final scrollable = find
              .descendant(of: scrollView, matching: find.byType(Scrollable))
              .first;
          final position = tester.state<ScrollableState>(scrollable).position;
          expect(position.maxScrollExtent, greaterThan(0));
          await tester.drag(scrollView, const Offset(0, -400));
          await tester.pumpAndSettle();
          expect(position.pixels, position.maxScrollExtent);
          final bottomLabel = ruleset == DifficultyCalculatorRuleset.dnd2014
              ? 'Deadly:'
              : layout.name == 'mobile'
              ? 'Single Cap:'
              : 'One Creature Cap:';
          final bottom = tester.getBottomLeft(find.text(bottomLabel)).dy;
          expect(
            bottom,
            lessThanOrEqualTo(tester.getBottomLeft(scrollView).dy),
          );
          await tester.drag(scrollView, const Offset(0, 400));
          await tester.pumpAndSettle();
          expect(position.pixels, 0);
        }
      },
      variant: TargetPlatformVariant({layout.platform}),
    );
  }

  testWidgets(
    'completed runner reports missing participant details',
    (tester) async {
      tester.view.physicalSize = const Size(1600, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          home: RunCombatPage(
            readOnly: true,
            encounter: Encounter(
              name: 'Completed',
              currentTurnIndex: 0,
              combatants: [_player(0, -1)],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Player 0'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Could not load combatant details:'),
        findsWidgets,
      );
      expect(find.textContaining('could not be found'), findsWidgets);
    },
    variant: TargetPlatformVariant({TargetPlatform.windows}),
  );

  for (final isCopy in [false, true]) {
    testWidgets('return discards ${isCopy ? 'copied' : 'existing'} edits', (
      tester,
    ) async {
      final id = await saveEncounter(
        db,
        Encounter(
          name: 'Test',
          currentTurnIndex: 0,
          combatants: [_player(0, playerIds[0])],
        ),
      );
      final encounter = (await loadEncounter(db, id))!;
      final combatant = encounter.combatants.single;
      await _openBuilder(tester, () => encounter, isCopy: isCopy);
      await tester.tap(find.byTooltip('Encounter actions'));
      await tester.pumpAndSettle();
      expect(find.text('Start'), findsOneWidget);
      tester.state<NavigatorState>(find.byType(Navigator).first).pop();
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Open menu'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Return'));
      await tester.pumpAndSettle();
      expect(find.text('Open builder'), findsOneWidget);
      expect(find.byType(AlertDialog), findsNothing);
      await tester.tap(find.text('Open builder'));
      await tester.pumpAndSettle();

      await _enterInitiative(tester, 'Player 0', '17');
      expect(combatant.initiative, 0);

      await tester.tap(find.byTooltip('Open menu'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Return'));
      await tester.pumpAndSettle();
      expect(find.text('Exit without saving?'), findsOneWidget);
      await tester.tap(find.text('Exit without saving'));
      await tester.pumpAndSettle();
      expect(find.text('Open builder'), findsOneWidget);
      expect(combatant.initiative, 0);
      expect((await loadEncounter(db, id))!.combatants.single.initiative, 0);
      expect(await db.select(db.encounters).get(), hasLength(1));
    });
  }

  for (final width in [400.0, 1200.0]) {
    testWidgets(
      'running encounter editor hides Start at width $width',
      (tester) async {
        tester.view.physicalSize = Size(width, 1000);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          MaterialApp(
            home: RunCombatPage(
              encounter: Encounter(
                name: 'Test',
                currentTurnIndex: 0,
                combatants: [_player(0, playerIds[0])],
              ),
            ),
          ),
        );
        await tester.tap(find.text('Edit'));
        await tester.pumpAndSettle();
        if (width == 400.0) {
          expect(find.byTooltip('Save Encounter'), findsOneWidget);
          expect(find.byTooltip('Start Encounter'), findsNothing);
        } else {
          expect(find.text('Save'), findsOneWidget);
          expect(find.text('Start'), findsNothing);
        }

        await tester.tap(find.byTooltip('Open menu'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Return'));
        await tester.pumpAndSettle();
        expect(find.byType(RunCombatPage), findsOneWidget);
        expect(find.byType(AlertDialog), findsNothing);
      },
      variant: TargetPlatformVariant.desktop(),
    );
  }

  testWidgets(
    'discarding editor changes preserves the running encounter',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final id = await saveEncounter(
        db,
        Encounter(
          name: 'Test',
          currentTurnIndex: 0,
          combatants: [_player(0, playerIds[0])],
        ),
      );
      final encounter = (await loadEncounter(db, id))!;
      await tester.pumpWidget(
        MaterialApp(
          routes: {'/home': (_) => const Scaffold(body: Text('Home'))},
          home: RunCombatPage(encounter: encounter),
        ),
      );
      await tester.enterText(find.byType(TextField).last, 'Running note');
      await tester.tap(find.text('Edit'));
      await tester.pumpAndSettle();

      await _enterInitiative(tester, 'Player 0', '17');
      await tester.tap(find.byType(CreatureCard).first);
      await tester.pumpAndSettle();
      expect(_builderCard('Goblin'), findsOneWidget);
      expect(encounter.combatants.single.initiative, 0);

      await tester.tap(find.byTooltip('Open menu'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Return'));
      await tester.pumpAndSettle();
      expect(find.text('Exit without saving?'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(_builderCard('Goblin'), findsOneWidget);

      await tester.tap(find.byTooltip('Open menu'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Return'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Exit without saving'));
      await tester.pumpAndSettle();
      expect(find.byType(EncounterBuildPage), findsNothing);
      expect(find.byType(RunCombatantCard), findsOneWidget);
      expect(
        tester
            .widget<RunCombatantCard>(find.byType(RunCombatantCard))
            .combatant
            .isBlinded,
        isFalse,
      );
      expect(encounter.combatants.single.initiative, 0);
      expect(find.text('Running note'), findsOneWidget);
      expect((await loadEncounter(db, id))!.combatants.length, 1);

      await tester.tap(find.text('Exit'));
      await tester.pumpAndSettle();
      expect(find.text('Exit without saving?'), findsOneWidget);
    },
    variant: TargetPlatformVariant.desktop(),
  );

  for (final change in [
    'name',
    'notes',
    'initiative',
    'condition',
    'add creature',
    'remove combatant',
  ]) {
    testWidgets(
      'editor $change change prompts on system back',
      (tester) async {
        tester.view.physicalSize = const Size(1200, 1000);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(
          MaterialApp(
            home: RunCombatPage(
              encounter: Encounter(
                name: 'Test',
                currentTurnIndex: 0,
                combatants: [_player(0, playerIds[0])],
              ),
            ),
          ),
        );
        await tester.tap(find.text('Edit'));
        await tester.pumpAndSettle();
        switch (change) {
          case 'name':
            await tester.enterText(
              find.widgetWithText(TextFormField, 'Encounter Name'),
              'Changed',
            );
          case 'notes':
            await tester.enterText(
              find.widgetWithText(TextFormField, 'Encounter Notes'),
              'Changed',
            );
          case 'initiative':
            await _enterInitiative(tester, 'Player 0', '17');
          case 'condition':
            await tester.tap(find.text('Conditions'));
            await tester.pumpAndSettle();
            await tester.tap(find.text('Blinded'));
          case 'add creature':
            await tester.tap(find.byType(CreatureCard).first);
          case 'remove combatant':
            await tester.tap(
              find.descendant(
                of: _builderCard('Player 0'),
                matching: find.byIcon(Icons.delete),
              ),
            );
        }
        await tester.pump();
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(find.text('Exit without saving?'), findsOneWidget);
        await tester.tap(find.text('Exit without saving'));
        await tester.pumpAndSettle();
        expect(find.byType(EncounterBuildPage), findsNothing);
        expect(find.byType(RunCombatantCard), findsOneWidget);
      },
      variant: TargetPlatformVariant.desktop(),
    );
  }

  testWidgets('reverted editor changes return without confirmation', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        home: RunCombatPage(
          encounter: Encounter(
            name: 'Test',
            currentTurnIndex: 0,
            combatants: [_player(0, playerIds[0])],
          ),
        ),
      ),
    );
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    await _enterInitiative(tester, 'Player 0', '17');
    await _enterInitiative(tester, 'Player 0', '0');
    await tester.tap(find.byTooltip('Open menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Return'));
    await tester.pumpAndSettle();
    expect(find.byType(EncounterBuildPage), findsNothing);
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets(
    'saving from the encounter editor resets exit confirmation',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final id = await saveEncounter(
        db,
        Encounter(
          name: 'Test',
          currentTurnIndex: 0,
          combatants: [_player(0, playerIds[0])],
        ),
      );
      final encounter = (await loadEncounter(db, id))!;
      await tester.pumpWidget(
        MaterialApp(
          routes: {'/home': (_) => const Scaffold(body: Text('Home'))},
          home: RunCombatPage(encounter: encounter),
        ),
      );
      await tester.enterText(find.byType(TextField).last, 'Saved note');
      await tester.tap(find.text('Edit'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(CreatureCard).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      final saved = (await loadEncounter(db, id))!;
      expect(saved.encounterNotes, 'Saved note');
      expect(
        saved.combatants.map((combatant) => combatant.name),
        contains('Goblin'),
      );
      expect(find.byType(RunCombatantCard), findsNWidgets(2));

      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Exit'));
      await tester.pumpAndSettle();
      expect(find.text('Home'), findsOneWidget);
      expect(find.byType(AlertDialog), findsNothing);
    },
    variant: TargetPlatformVariant.desktop(),
  );

  for (final width in [400.0, 1200.0]) {
    testWidgets('combat statblock disables printing at width $width', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          home: RunCombatPage(
            encounter: Encounter(
              name: 'Test',
              currentTurnIndex: 0,
              combatants: [
                Combatant(
                  name: 'Goblin',
                  isPlayer: false,
                  maxHitPoints: 10,
                  initiative: 10,
                  quantity: 1,
                  creatureId: creatureId,
                ),
              ],
            ),
          ),
        ),
      );

      final card = find.byType(RunCombatantCard);
      tester.widget<RunCombatantCard>(card).onTap!();
      await tester.pumpAndSettle();

      final printButton = find.widgetWithText(ElevatedButton, 'Print');
      expect(printButton, findsOneWidget);
      expect(tester.widget<ElevatedButton>(printButton).onPressed, isNull);
    });
  }

  testWidgets('entered initiative survives saving, reopening, and starting', (
    tester,
  ) async {
    Encounter encounter = Encounter(
      name: 'Initiative test',
      currentTurnIndex: 0,
      combatants: [
        _player(0, playerIds[0]),
        Combatant(
          name: 'Goblin',
          isPlayer: false,
          maxHitPoints: 10,
          initiative: 0,
          quantity: 1,
          creatureId: creatureId,
        ),
      ],
    );
    await _openBuilder(tester, () => encounter);
    await _enterInitiative(tester, 'Player 0', '17');
    await _enterInitiative(tester, 'Goblin', '11');
    await _tapMobileBuilderAction(tester, 'Save');
    await tester.pumpAndSettle();

    final saved = await db.select(db.encounters).getSingle();
    encounter = (await loadEncounter(db, saved.id))!;
    expect(_initiatives(encounter), {'Player 0': 17, 'Goblin': 11});

    await tester.tap(find.text('Open builder'));
    await tester.pumpAndSettle();
    await _tapMobileBuilderAction(tester, 'Start');
    await tester.pumpAndSettle();
    final started = tester.widget<RunCombatPage>(find.byType(RunCombatPage));
    expect(_initiatives(started.encounter!), {'Player 0': 17, 'Goblin': 11});
  });

  testWidgets(
    'mobile encounter menu rolls, saves, and starts',
    (tester) async {
      final encounter = Encounter(
        name: 'Mobile encounter',
        currentTurnIndex: 0,
        combatants: [
          Combatant(
            name: 'Goblin',
            isPlayer: false,
            maxHitPoints: 10,
            initiative: 99,
            quantity: 1,
            creatureId: creatureId,
          ),
        ],
      );
      await _openBuilder(tester, () => encounter);
      expect(find.byTooltip('Players'), findsOneWidget);
      expect(find.byTooltip('Bestiary'), findsOneWidget);
      expect(find.byTooltip('Roll Initiative'), findsNothing);
      expect(find.byTooltip('Save Encounter'), findsNothing);
      expect(find.byTooltip('Start Encounter'), findsNothing);

      await tester.tap(find.byTooltip('Encounter actions'));
      await tester.pumpAndSettle();
      expect(find.text('Save'), findsOneWidget);
      expect(find.text('Start'), findsOneWidget);
      await tester.tap(find.text('Roll'));
      await tester.pumpAndSettle();
      expect(
        int.parse(_initiativeText(tester, 'Goblin')),
        inInclusiveRange(1, 20),
      );

      await tester.tap(find.byTooltip('Encounter actions'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      final saved = await db.select(db.encounters).getSingle();
      expect(
        (await loadEncounter(db, saved.id))!.combatants.single.initiative,
        inInclusiveRange(1, 20),
      );

      await tester.tap(find.text('Open builder'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Encounter actions'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Start'));
      await tester.pumpAndSettle();
      expect(find.byType(RunCombatPage), findsOneWidget);
    },
    variant: TargetPlatformVariant({TargetPlatform.android}),
  );

  testWidgets(
    'mobile menu respects catalog loading and running editor',
    (tester) async {
      final loadDatabase = Completer<void>();
      await db.close();
      db = AppDatabase(
        LazyDatabase(() async {
          await loadDatabase.future;
          return NativeDatabase.memory();
        }),
      );
      setDatabaseForTesting(db);
      tester.view.physicalSize = const Size(400, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          home: EncounterBuildPage(
            encounter: Encounter(
              name: 'Running',
              currentTurnIndex: 0,
              combatants: [],
            ),
            editingRunningEncounter: true,
          ),
        ),
      );
      final menu = tester.widget<PopupMenuButton<void>>(
        find.byType(PopupMenuButton<void>),
      );
      final items = menu.itemBuilder(tester.element(find.byType(AppBar)));
      expect(items.whereType<PopupMenuItem<void>>().last.enabled, isFalse);
      loadDatabase.complete();
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Encounter actions'));
      await tester.pumpAndSettle();
      expect(find.text('Save'), findsOneWidget);
      expect(find.text('Start'), findsNothing);
      expect(
        tester
            .widget<PopupMenuItem<void>>(
              find.widgetWithText(PopupMenuItem<void>, 'Roll'),
            )
            .enabled,
        isTrue,
      );
    },
    variant: TargetPlatformVariant({TargetPlatform.android}),
  );

  testWidgets(
    'narrow initiative rolls update creature cards and save',
    (tester) async {
      await (db.update(db.creatures)..where((row) => row.id.equals(creatureId)))
          .write(const CreaturesCompanion(dexterity: Value(50)));
      final slowId = await db
          .into(db.creatures)
          .insert(
            CreaturesCompanion.insert(
              name: 'Slow creature',
              dexterity: const Value(-32),
            ),
          );
      final encounter = Encounter(
        name: 'Rolled initiative',
        currentTurnIndex: 0,
        combatants: [
          _player(0, playerIds[0])..initiative = 17,
          Combatant(
            name: 'Goblin',
            isPlayer: false,
            maxHitPoints: 10,
            initiative: 99,
            quantity: 2,
            creatureId: creatureId,
          ),
          Combatant(
            name: 'Slow creature',
            isPlayer: false,
            maxHitPoints: 10,
            initiative: 99,
            quantity: 1,
            creatureId: slowId,
          ),
        ],
      );
      await _openBuilder(tester, () => encounter);
      await _enterInitiative(tester, 'Goblin', '99');
      final quantity = find
          .descendant(
            of: _builderCard('Goblin'),
            matching: find.byType(TextFormField),
          )
          .last;
      await tester.enterText(quantity, '3');
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Roll Initiative'));
      await tester.pumpAndSettle();

      final goblin = tester.widget<BuildCombatantCard>(_builderCard('Goblin'));
      final slow = tester.widget<BuildCombatantCard>(
        _builderCard('Slow creature'),
      );
      expect(goblin.combatant.initiative, inInclusiveRange(21, 40));
      expect(slow.combatant.initiative, inInclusiveRange(-20, -1));
      expect(
        _initiativeText(tester, 'Goblin'),
        '${goblin.combatant.initiative}',
      );
      expect(
        _initiativeText(tester, 'Slow creature'),
        '${slow.combatant.initiative}',
      );
      expect(_initiativeText(tester, 'Player 0'), '17');
      expect(goblin.combatant.quantity, 3);

      await _enterInitiative(tester, 'Goblin', '99');
      await _enterInitiative(tester, 'Slow creature', '-30');
      expect(slow.combatant.initiative, -30);
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Roll Initiative'));
      await tester.pumpAndSettle();
      final goblinRoll = goblin.combatant.initiative;
      final slowRoll = slow.combatant.initiative;
      expect(goblinRoll, inInclusiveRange(21, 40));
      expect(slowRoll, inInclusiveRange(-20, -1));
      expect(_initiativeText(tester, 'Goblin'), '$goblinRoll');
      expect(_initiativeText(tester, 'Slow creature'), '$slowRoll');

      await tester.tap(find.byTooltip('Save Encounter'));
      await tester.pumpAndSettle();
      final savedRow = await db.select(db.encounters).getSingle();
      final saved = (await loadEncounter(db, savedRow.id))!;
      expect(saved.combatants.singleWhere((c) => c.isPlayer).initiative, 17);
      final goblins = saved.combatants.where((c) => c.creatureId == creatureId);
      expect(goblins, hasLength(3));
      expect(goblins.every((c) => c.initiative == goblinRoll), isTrue);
      expect(
        saved.combatants.singleWhere((c) => c.creatureId == slowId).initiative,
        slowRoll,
      );
    },
    variant: TargetPlatformVariant({TargetPlatform.windows}),
  );

  testWidgets(
    'missing creatures prevent partial initiative rolls',
    (tester) async {
      final encounter = Encounter(
        name: 'Missing creature',
        currentTurnIndex: 0,
        combatants: [
          Combatant(
            name: 'Goblin',
            isPlayer: false,
            maxHitPoints: 10,
            initiative: 42,
            quantity: 1,
            creatureId: creatureId,
          ),
          Combatant(
            name: 'Missing',
            isPlayer: false,
            maxHitPoints: 10,
            initiative: 43,
            quantity: 1,
            creatureId: -1,
          ),
        ],
      );
      await _openBuilder(tester, () => encounter);
      await tester.tap(find.byTooltip('Roll Initiative'));
      await tester.pump();
      expect(
        find.textContaining('creature "Missing" was not found'),
        findsOneWidget,
      );
      expect(_initiativeText(tester, 'Goblin'), '42');
      expect(_initiativeText(tester, 'Missing'), '43');
    },
    variant: TargetPlatformVariant({TargetPlatform.windows}),
  );

  testWidgets(
    'rolls and saves creatures outside the visible list',
    (tester) async {
      final encounter = Encounter(
        name: 'Long encounter',
        currentTurnIndex: 0,
        combatants: [
          for (var index = 0; index < 12; index++)
            Combatant(
              name: 'Goblin $index',
              isPlayer: false,
              maxHitPoints: 10,
              initiative: 99,
              quantity: 1,
              creatureId: creatureId,
            ),
        ],
      );
      await _openBuilder(tester, () => encounter);
      expect(_builderCard('Goblin 11'), findsNothing);
      await tester.tap(find.byTooltip('Roll Initiative'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Save Encounter'));
      await tester.pumpAndSettle();

      final savedRow = await db.select(db.encounters).getSingle();
      final saved = (await loadEncounter(db, savedRow.id))!;
      expect(saved.combatants, hasLength(12));
      for (final combatant in saved.combatants) {
        expect(combatant.initiative, inInclusiveRange(1, 20));
      }
    },
    variant: TargetPlatformVariant({TargetPlatform.windows}),
  );

  testWidgets(
    'roll button waits for creature catalog to load',
    (tester) async {
      tester.view.physicalSize = const Size(600, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          home: EncounterBuildPage(
            encounter: Encounter(
              name: 'Loading',
              currentTurnIndex: 0,
              combatants: [],
            ),
          ),
        ),
      );
      final rollButton = find.ancestor(
        of: find.byIcon(Icons.casino),
        matching: find.byType(IconButton),
      );
      expect(tester.widget<IconButton>(rollButton).onPressed, isNull);
      await tester.pumpAndSettle();
      expect(tester.widget<IconButton>(rollButton).onPressed, isNotNull);
    },
    variant: TargetPlatformVariant({TargetPlatform.windows}),
  );

  testWidgets(
    'wide builder exposes the roll button',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          home: EncounterBuildPage(
            encounter: Encounter(
              name: 'Wide',
              currentTurnIndex: 0,
              combatants: [],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final roll = find.byWidgetPredicate(
        (widget) => widget is IconButton && widget.tooltip == 'Roll Initiative',
      );
      expect(roll, findsOneWidget);
      expect(tester.widget<IconButton>(roll).onPressed, isNotNull);
    },
    variant: TargetPlatformVariant.desktop(),
  );

  testWidgets('ally changes survive builder and live combat saves', (
    tester,
  ) async {
    Encounter encounter = Encounter(
      name: 'Ally test',
      currentTurnIndex: 0,
      combatants: [
        Combatant(
          name: 'Goblin',
          isPlayer: false,
          maxHitPoints: 10,
          initiative: 11,
          quantity: 1,
          creatureId: creatureId,
        ),
      ],
    );
    await _openBuilder(tester, () => encounter);
    final ally = find.byKey(const ValueKey('combatant-ally-checkbox'));
    await tester.tap(ally);
    await tester.pump();
    await _tapMobileBuilderAction(tester, 'Save');
    await tester.pumpAndSettle();

    final saved = await db.select(db.encounters).getSingle();
    encounter = (await loadEncounter(db, saved.id))!;
    expect(encounter.combatants.single.isAlly, isTrue);
    await tester.tap(find.text('Open builder'));
    await tester.pumpAndSettle();
    await _tapMobileBuilderAction(tester, 'Start');
    await tester.pumpAndSettle();
    expect(tester.widget<Checkbox>(ally).value, isTrue);

    await tester.tap(ally);
    await tester.pump();
    await tester.tap(find.text('Save & Exit'));
    await tester.pumpAndSettle();
    expect(
      (await loadEncounter(db, saved.id))!.combatants.single.isAlly,
      isFalse,
    );
  });

  testWidgets('difficulty calculator excludes allies until unchecked', (
    tester,
  ) async {
    await (db.update(db.creatures)..where((row) => row.id.equals(creatureId)))
        .write(const CreaturesCompanion(challengeRating: Value('1/4')));
    final encounter = Encounter(
      name: 'Difficulty test',
      currentTurnIndex: 0,
      combatants: [
        _player(0, playerIds[0]),
        Combatant(
          name: 'Enemy',
          isPlayer: false,
          maxHitPoints: 10,
          initiative: 11,
          quantity: 1,
          creatureId: creatureId,
        ),
        Combatant(
          name: 'Ally',
          isPlayer: false,
          maxHitPoints: 10,
          initiative: 12,
          quantity: 2,
          creatureId: creatureId,
          isAlly: true,
        ),
      ],
    );
    await _openBuilder(tester, () => encounter);

    void expectCalculator(List<int> xp, List<double?> cr) {
      final calculator = tester.widget<DifficultyCalculator>(
        find.byType(DifficultyCalculator),
      );
      expect(calculator.monsterXp, xp);
      expect(calculator.monsterCr, cr);
      expect(calculator.partyLevels.length, 1);
    }

    expectCalculator([50], [0.25]);
    final ally = find.descendant(
      of: _builderCard('Ally'),
      matching: find.byKey(const ValueKey('combatant-ally-checkbox')),
    );
    await tester.ensureVisible(ally);
    await tester.tap(ally);
    await tester.pump();
    expectCalculator([50, 50, 50], [0.25, 0.25, 0.25]);

    await tester.tap(ally);
    await tester.pump();
    expectCalculator([50], [0.25]);
  });

  for (final action in ['Start', 'Save']) {
    testWidgets('initiative survives scrolling out of view before $action', (
      tester,
    ) async {
      final encounter = Encounter(
        name: 'Long encounter',
        currentTurnIndex: 0,
        combatants: [
          for (var index = 0; index < playerIds.length; index++)
            _player(index, playerIds[index]),
        ],
      );
      await _openBuilder(tester, () => encounter);
      await _enterInitiative(tester, 'Player 0', '19');
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();

      await _scrollToLastCombatant(tester);
      expect(_builderCard('Player 0'), findsNothing);
      expect(_builderCard('Player 11'), findsOneWidget);
      await _enterInitiative(tester, 'Player 11', '8');
      await _tapMobileBuilderAction(tester, action);
      await tester.pumpAndSettle();

      final Encounter result;
      if (action == 'Start') {
        result = tester
            .widget<RunCombatPage>(find.byType(RunCombatPage))
            .encounter!;
      } else {
        final saved = await db.select(db.encounters).getSingle();
        result = (await loadEncounter(db, saved.id))!;
      }
      expect(_initiatives(result)['Player 11'], 8);
      expect(_initiatives(result)['Player 0'], 19);
    });

    testWidgets(
      'rejects a blank initiative scrolled out of view before $action',
      (tester) async {
        final encounter = Encounter(
          name: 'Invalid initiative',
          currentTurnIndex: 0,
          combatants: [
            for (var index = 0; index < playerIds.length; index++)
              _player(index, playerIds[index]),
          ],
        );
        await _openBuilder(tester, () => encounter);
        await _enterInitiative(tester, 'Player 0', '');
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pumpAndSettle();
        await _scrollToLastCombatant(tester);
        expect(_builderCard('Player 0'), findsNothing);

        await _tapMobileBuilderAction(tester, action);
        await tester.pumpAndSettle();

        expect(
          find.text('Enter a valid initiative for every combatant.'),
          findsOneWidget,
        );
        expect(find.byType(RunCombatPage), findsNothing);
        expect(await db.select(db.encounters).get(), isEmpty);
      },
    );
  }
}

Combatant _player(int index, int id) => Combatant(
  name: 'Player $index',
  isPlayer: true,
  maxHitPoints: 10,
  initiative: 0,
  quantity: 1,
  playerId: id,
);

Future<void> _openBuilder(
  WidgetTester tester,
  Encounter Function() encounter, {
  bool isCopy = false,
}) async {
  tester.view.physicalSize = const Size(600, 1200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      routes: {'/home': (_) => const Scaffold()},
      home: Scaffold(
        body: Builder(
          builder: (context) => ElevatedButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) =>
                    EncounterBuildPage(encounter: encounter(), isCopy: isCopy),
              ),
            ),
            child: const Text('Open builder'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Open builder'));
  await tester.pumpAndSettle();
}

Future<void> _tapMobileBuilderAction(WidgetTester tester, String action) async {
  await tester.tap(find.byTooltip('Encounter actions'));
  await tester.pumpAndSettle();
  await tester.tap(find.text(action));
}

Finder _builderCard(String name) => find.byWidgetPredicate(
  (widget) => widget is BuildCombatantCard && widget.combatant.name == name,
);

String _initiativeText(WidgetTester tester, String name) {
  final field = find.descendant(
    of: _builderCard(name),
    matching: find.widgetWithText(TextFormField, 'Init'),
  );
  return tester
      .widget<EditableText>(
        find.descendant(of: field, matching: find.byType(EditableText)),
      )
      .controller
      .text;
}

Future<void> _scrollToLastCombatant(WidgetTester tester) async {
  for (var index = 0; index < 5; index++) {
    final scrollable = find
        .ancestor(
          of: find.byType(BuildCombatantCard).first,
          matching: find.byType(Scrollable),
        )
        .first;
    await tester.drag(scrollable, const Offset(0, -600));
    await tester.pumpAndSettle();
  }
}

Future<void> _enterInitiative(
  WidgetTester tester,
  String name,
  String value,
) async {
  final field = find.descendant(
    of: _builderCard(name),
    matching: find.widgetWithText(TextFormField, 'Init'),
  );
  await tester.ensureVisible(field);
  await tester.enterText(field, value);
  await tester.pumpAndSettle();
}

Map<String, int?> _initiatives(Encounter encounter) => {
  for (final combatant in encounter.combatants)
    combatant.name: combatant.initiative,
};
