import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gmdex/components/navigation_sidebar.dart';
import 'package:gmdex/components/player_details.dart';
import 'package:gmdex/database/database.dart';
import 'package:gmdex/database/database_initialize.dart';
import 'package:gmdex/pages/combat_page.dart';
import 'package:gmdex/pages/combat_run_page.dart';
import 'package:gmdex/pages/encounters_page.dart';
import 'package:gmdex/pages/home_page.dart';
import 'package:gmdex/pages/players_page.dart';
import 'package:gmdex/pages/session_page.dart';
import 'package:gmdex/pages/session_player_page.dart';
import 'package:gmdex/session_state.dart';
import 'package:gmdex/theme/apptheme.dart';

void main() {
  late AppDatabase db;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    setDatabaseForTesting(db);
    await db
        .into(db.players)
        .insert(
          PlayersCompanion.insert(
            pName: 'Arya',
            pClass: 'Rogue',
            pHitPoints: const Value(25),
          ),
        );
    await db
        .into(db.players)
        .insert(PlayersCompanion.insert(pName: 'Borin', pClass: 'Fighter'));
  });

  tearDown(() async {
    isSession = false;
    await db.close();
  });

  Future<void> startSession(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        home: const MyHomePage(),
        routes: {
          '/home': (_) => const MyHomePage(),
          '/session': (_) => const SessionModePage(),
        },
      ),
    );
    await tester.tap(find.text('Session Mode'));
    await tester.pumpAndSettle();
  }

  testWidgets('canceling initial player selection returns home', (
    tester,
  ) async {
    await startSession(tester, const Size(400, 800));
    expect(isSession, isTrue);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 1));

    expect(isSession, isFalse);
    expect(find.byType(MyHomePage), findsOneWidget);
    expect(find.byType(SessionModePage), findsNothing);
  });

  testWidgets('dismissing initial selection returns home from the root route', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: const SessionModePage(),
        routes: {'/home': (_) => const MyHomePage()},
      ),
    );
    await tester.pumpAndSettle();
    expect(isSession, isTrue);

    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 1));

    expect(isSession, isFalse);
    expect(find.byType(MyHomePage), findsOneWidget);
    expect(find.byType(SessionModePage), findsNothing);
  });

  testWidgets('canceling a later selection keeps the session and players', (
    tester,
  ) async {
    await startSession(tester, const Size(400, 800));
    await tester.tap(find.text('Arya'));
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Select players'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Borin'));
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(isSession, isTrue);
    expect(find.text('Arya'), findsOneWidget);
    expect(find.text('Borin'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
  });

  testWidgets('session players fill a responsive two-column layout', (
    tester,
  ) async {
    await db
        .into(db.players)
        .insert(
          PlayersCompanion.insert(
            pName: 'Cora',
            pClass: 'Wizard',
            pNotes: const Value(
              'A longer note that wraps across multiple lines in the player '
              'details and must remain accessible when the page is scrolled.',
            ),
          ),
        );
    final players = await db.select(db.players).get();
    tester.view.physicalSize = const Size(1200, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: SessionPlayerPage(
          players: Stream.value(players),
          selectedPlayerIds: players.map((player) => player.pId).toSet(),
          onSelectPlayers: () {},
          onExitSession: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    final details = find.byType(PlayerDetails);
    expect(details, findsNWidgets(3));
    expect(tester.getSize(details.at(0)).width, 588);
    expect(tester.getSize(details.at(1)).width, 588);
    expect(tester.getTopLeft(details.at(0)).dx, AppSpacing.spacingMedium);
    expect(
      tester.getTopLeft(details.at(1)).dx -
          tester.getTopRight(details.at(0)).dx,
      AppSpacing.spacingMedium,
    );
    expect(
      tester.getTopRight(details.at(1)).dx,
      1200 - AppSpacing.spacingMedium,
    );
    expect(
      tester.getTopLeft(details.at(0)).dy,
      tester.getTopLeft(details.at(1)).dy,
    );
    expect(
      tester.getTopLeft(details.at(2)).dy,
      greaterThan(tester.getBottomLeft(details.at(0)).dy),
    );

    await tester.ensureVisible(find.text('Cora'));
    await tester.pumpAndSettle();
    expect(find.textContaining('A longer note'), findsOneWidget);

    tester.view.physicalSize = const Size(600, 600);
    await tester.pumpAndSettle();
    expect(tester.getSize(details.at(0)).width, 288);
    expect(
      tester.getTopLeft(details.at(0)).dy,
      tester.getTopLeft(details.at(1)).dy,
    );

    tester.view.physicalSize = const Size(320, 600);
    await tester.pumpAndSettle();
    expect(tester.getSize(details.at(0)).width, 304);
    expect(
      tester.getTopLeft(details.at(1)).dy,
      greaterThan(tester.getTopLeft(details.at(0)).dy),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('session player details hide management actions', (tester) async {
    final player = (await db.select(db.players).get()).first;
    await tester.pumpWidget(
      MaterialApp(
        home: SessionPlayerPage(
          players: Stream.value([player]),
          selectedPlayerIds: {player.pId},
          onSelectPlayers: () {},
          onExitSession: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(player.pName), findsOneWidget);
    expect(find.text('Edit'), findsNothing);
    expect(find.text('Copy'), findsNothing);
    expect(find.text('Delete'), findsNothing);
    expect(
      tester.getTopLeft(find.text(player.pName)).dy -
          tester.getTopLeft(find.byType(PlayerDetails)).dy,
      AppSpacing.spacingSmall,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: PlayerDetails(player: player)),
      ),
    );
    expect(find.text('Edit'), findsOneWidget);
    expect(find.text('Copy'), findsOneWidget);
    expect(find.text('Delete'), findsOneWidget);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PlayerDetails(
            player: player,
            showManagementActions: false,
            onNotesPressed: () {},
          ),
        ),
      ),
    );
    expect(find.text('Notes'), findsOneWidget);
    expect(find.text('Edit'), findsNothing);
  });

  testWidgets(
    'selection persists across narrow navigation and can be changed',
    (tester) async {
      await startSession(tester, const Size(320, 480));
      expect(find.text('Select session players'), findsOneWidget);
      await tester.tap(find.text('Arya'));
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
      expect(find.byType(PlayerDetails), findsOneWidget);
      expect(find.text('Arya'), findsOneWidget);
      expect(find.text('Borin'), findsNothing);
      await (db.update(db.players)..where((p) => p.pName.equals('Arya'))).write(
        const PlayersCompanion(pHitPoints: Value(30)),
      );
      await tester.pumpAndSettle();
      expect(find.text('30'), findsOneWidget);

      await tester.tap(find.text('Players').last);
      await tester.pumpAndSettle();
      expect(find.byType(PlayersPage), findsOneWidget);
      expect(find.byType(SessionPlayerPage), findsNothing);
      await tester.tap(find.text('Session'));
      await tester.pumpAndSettle();
      expect(find.text('Arya'), findsOneWidget);

      await tester.tap(find.byTooltip('Select players'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Borin'));
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
      expect(find.byType(PlayerDetails), findsNWidgets(2));

      await tester.tap(find.text('Exit Session'));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 1));
      expect(find.byType(MyHomePage), findsOneWidget);
      expect(isSession, isFalse);
    },
    variant: TargetPlatformVariant({
      TargetPlatform.windows,
      TargetPlatform.android,
    }),
  );

  testWidgets(
    'wide session splits the view and opens builder full-screen',
    (tester) async {
      await startSession(tester, const Size(1200, 900));
      await tester.tap(find.text('Arya'));
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();

      expect(tester.getSize(find.byType(SessionPlayerPage)).width, 599.5);
      expect(find.text('Arya'), findsOneWidget);
      expect(find.text('Encounters'), findsWidgets);

      await tester.tap(find.text('Players').last);
      await tester.pumpAndSettle();
      expect(find.byType(PlayersPage), findsOneWidget);
      expect(find.byType(SessionPlayerPage), findsOneWidget);
      await tester.tap(find.text('Encounters').last);
      await tester.pumpAndSettle();

      tester.view.physicalSize = const Size(600, 900);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Session'));
      await tester.pumpAndSettle();
      expect(find.text('Arya'), findsOneWidget);
      tester.view.physicalSize = const Size(1200, 900);
      await tester.pumpAndSettle();
      expect(find.text('Arya'), findsOneWidget);

      await tester.tap(find.byTooltip('Create encounter'));
      await tester.pumpAndSettle();
      expect(tester.getSize(find.byType(EncounterBuildPage)).width, 1200);
      await tester.tap(find.text('Start'));
      await tester.pumpAndSettle();
      expect(tester.getSize(find.byType(RunCombatPage)).width, 1200);
      await tester.tap(find.text('Exit'));
      await tester.pumpAndSettle();
      expect(find.text('Arya'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 1));
    },
    variant: TargetPlatformVariant({TargetPlatform.windows}),
  );

  testWidgets(
    'session sidebar keeps tool navigation and omits Settings',
    (tester) async {
      await startSession(tester, const Size(400, 800));
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Encounters').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Open navigation menu'));
      await tester.pumpAndSettle();
      expect(find.byType(Drawer), findsOneWidget);
      expect(find.byType(NavigationSidebar), findsOneWidget);
      expect(find.text('Browse'), findsOneWidget);
      expect(find.text('Create'), findsOneWidget);
      expect(find.text('Completed'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(Drawer),
          matching: find.text('Settings'),
        ),
        findsNothing,
      );
      expect(find.byType(BottomNavigationBar), findsOneWidget);
      expect(find.byType(EncountersPage), findsOneWidget);
      expect(isSession, isTrue);

      await tester.tap(find.text('Completed'));
      await tester.pumpAndSettle();
      expect(find.byType(EncountersPage), findsOneWidget);
      await tester.tap(find.byTooltip('Open navigation menu'));
      await tester.pumpAndSettle();
      expect(find.text('Completed'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(Drawer),
          matching: find.text('Settings'),
        ),
        findsNothing,
      );

      tester.view.physicalSize = const Size(2000, 800);
      await tester.pumpAndSettle();
      expect(find.byType(NavigationSidebar), findsOneWidget);
      expect(find.byType(BottomNavigationBar), findsOneWidget);
      expect(find.text('Browse'), findsOneWidget);
      expect(find.text('Create'), findsOneWidget);
      expect(find.text('Completed'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(NavigationSidebar),
          matching: find.text('Settings'),
        ),
        findsNothing,
      );

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 1));
    },
    variant: TargetPlatformVariant({TargetPlatform.android}),
  );

  testWidgets(
    'empty player list is explained and selection can be reopened',
    (tester) async {
      await db.delete(db.players).go();
      await startSession(tester, const Size(400, 800));
      expect(find.text('No players yet.'), findsOneWidget);
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
      expect(find.text('Select players for this session.'), findsOneWidget);
      await tester.tap(find.byTooltip('Select players'));
      await tester.pumpAndSettle();
      expect(find.text('No players yet.'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 1));
    },
    variant: TargetPlatformVariant({TargetPlatform.windows}),
  );
}
