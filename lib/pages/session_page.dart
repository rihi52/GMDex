import 'package:drift/drift.dart' show OrderingTerm;
import 'package:flutter/material.dart';
import 'package:gmdex/components/responsive_layout.dart';
import 'package:gmdex/database/database.dart';
import 'package:gmdex/database/database_initialize.dart';
import 'package:gmdex/pages/creatures_page.dart';
import 'package:gmdex/pages/encounters_page.dart';
import 'package:gmdex/pages/players_page.dart';
import 'package:gmdex/pages/session_player_page.dart';
import 'package:gmdex/pages/settings.dart';
import 'package:gmdex/pages/spells_page.dart';
import 'package:gmdex/session_state.dart';
import 'package:gmdex/theme/apptheme.dart';
import 'package:material_symbols_icons/symbols.dart';

class SessionModePage extends StatefulWidget {
  const SessionModePage({super.key});

  @override
  State<SessionModePage> createState() => _SessionModePageState();
}

class _SessionModePageState extends State<SessionModePage> {
  int _selectedIndex = 0;
  Set<int> _selectedPlayers = {};
  late final Stream<List<PlayerRow>> _players;
  final _toolNavigatorKeys = List.generate(
    6,
    (_) => GlobalKey<NavigatorState>(),
  );

  static const _pages = <Widget>[
    SizedBox.shrink(),
    EncountersPage(),
    PlayersPage(),
    CreaturesPage(),
    SpellsPage(),
    SettingsPage(),
  ];

  static const _items = <BottomNavigationBarItem>[
    BottomNavigationBarItem(icon: Icon(Symbols.group), label: 'Session'),
    BottomNavigationBarItem(icon: Icon(Symbols.swords), label: 'Encounters'),
    BottomNavigationBarItem(icon: Icon(Symbols.person), label: 'Players'),
    BottomNavigationBarItem(icon: Icon(Symbols.owl), label: 'Bestiary'),
    BottomNavigationBarItem(icon: Icon(Symbols.wand_shine), label: 'Spells'),
    BottomNavigationBarItem(icon: Icon(Symbols.settings), label: 'Settings'),
  ];

  @override
  void initState() {
    super.initState();
    isSession = true;
    _players = (database.select(
      database.players,
    )..orderBy([(player) => OrderingTerm.asc(player.pName)])).watch();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _choosePlayers(initial: true);
    });
  }

  @override
  void dispose() {
    isSession = false;
    super.dispose();
  }

  Future<void> _choosePlayers({bool initial = false}) async {
    final selected = Set<int>.of(_selectedPlayers);
    final result = await showDialog<Set<int>>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Select session players'),
          content: SizedBox(
            width: 400,
            height: 350,
            child: StreamBuilder<List<PlayerRow>>(
              stream: _players,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Center(
                    child: Text('Could not load players: ${snapshot.error}'),
                  );
                }
                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final players = snapshot.data!;
                if (players.isEmpty) {
                  return const Center(child: Text('No players yet.'));
                }
                return ListView.builder(
                  itemCount: players.length,
                  itemBuilder: (context, index) {
                    final player = players[index];
                    return CheckboxListTile(
                      title: Text(player.pName),
                      subtitle: Text(player.pClass),
                      value: selected.contains(player.pId),
                      onChanged: (checked) => setDialogState(() {
                        if (checked == true) {
                          selected.add(player.pId);
                        } else {
                          selected.remove(player.pId);
                        }
                      }),
                    );
                  },
                );
              },
            ),
          ),
          actions: [
            ElevatedButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(dialogContext, selected),
              child: const Text('Done'),
            ),
          ],
        ),
      ),
    );
    if (!mounted) return;
    if (result == null && initial) {
      _exitSession();
    } else if (result != null) {
      setState(() => _selectedPlayers = result);
    }
  }

  void _exitSession() {
    isSession = false;
    final navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.pop();
    } else {
      navigator.pushReplacementNamed('/home');
    }
  }

  Widget _toolNavigator(int index) {
    return NavigatorPopHandler<Object?>(
      key: ValueKey('session-tool-$index'),
      onPopWithResult: (result) =>
          _toolNavigatorKeys[index].currentState?.maybePop(result),
      child: Navigator(
        key: _toolNavigatorKeys[index],
        onGenerateRoute: (settings) {
          final page = switch (settings.name) {
            '/' => _pages[index],
            '/encounters' => const EncountersPage(),
            '/players' => const PlayersPage(),
            '/creatures' => const CreaturesPage(),
            '/spells' => const SpellsPage(),
            '/settings' => const SettingsPage(),
            _ => null,
          };
          if (page == null) return null;
          return MaterialPageRoute<void>(
            settings: settings,
            builder: (_) => page,
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final narrow = ResponsiveLayout.isNarrow(
          constraints.maxWidth,
          breakpoint: ResponsiveBreakpoints.navigation,
        );
        final toolIndex = _selectedIndex == 0 ? 1 : _selectedIndex;
        final players = SessionPlayerPage(
          players: _players,
          selectedPlayerIds: _selectedPlayers,
          onSelectPlayers: _choosePlayers,
          onExitSession: _exitSession,
        );
        final navigation = BottomNavigationBar(
          type: BottomNavigationBarType.fixed,
          selectedItemColor: AppColors.primaryLite,
          items: narrow ? _items : _items.sublist(1),
          currentIndex: narrow ? _selectedIndex : toolIndex - 1,
          onTap: (index) => setState(() {
            _selectedIndex = narrow ? index : index + 1;
          }),
        );

        if (narrow) {
          return Scaffold(
            body: _selectedIndex == 0
                ? players
                : _toolNavigator(_selectedIndex),
            bottomNavigationBar: navigation,
          );
        }
        return Scaffold(
          body: Row(
            children: [
              Expanded(
                child: Scaffold(
                  body: _toolNavigator(toolIndex),
                  bottomNavigationBar: navigation,
                ),
              ),
              const VerticalDivider(width: 1),
              Expanded(child: players),
            ],
          ),
        );
      },
    );
  }
}
