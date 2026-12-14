import 'package:flutter/material.dart';
import 'package:gmdex/components/player_details.dart';
import 'package:gmdex/database/database.dart';
import 'package:gmdex/theme/apptheme.dart';
import 'package:material_symbols_icons/symbols.dart';

const double _minimumPlayerWidth = 250;
const double _playerSpacing = AppSpacing.spacingMedium;

class SessionPlayerPage extends StatelessWidget {
  const SessionPlayerPage({
    super.key,
    required this.players,
    required this.selectedPlayerIds,
    required this.onSelectPlayers,
    required this.onExitSession,
  });

  final Stream<List<PlayerRow>> players;
  final Set<int> selectedPlayerIds;
  final VoidCallback onSelectPlayers;
  final VoidCallback onExitSession;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const Text('Session Players'),
        actions: [
          IconButton(
            tooltip: 'Select players',
            onPressed: onSelectPlayers,
            icon: const Icon(Symbols.group_add, color: AppColors.primaryLite,),
          ),
          ElevatedButton(
            onPressed: onExitSession,
            child: const Text('Exit Session'),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: StreamBuilder<List<PlayerRow>>(
        stream: players,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Text('Could not load players: ${snapshot.error}'),
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final selected = snapshot.data!
              .where((player) => selectedPlayerIds.contains(player.pId))
              .toList();
          if (selected.isEmpty) {
            return const Center(
              child: Text('Select players for this session.'),
            );
          }
          return LayoutBuilder(
            builder: (context, constraints) {
              final availableWidth = constraints.maxWidth - 2 * _playerSpacing;
              final columns =
                  availableWidth >= 2 * _minimumPlayerWidth + _playerSpacing
                  ? 2
                  : 1;
              final playerWidth =
                  ((availableWidth - (columns - 1) * _playerSpacing) / columns)
                      .clamp(0.0, double.infinity);

              return SingleChildScrollView(
                padding: const EdgeInsets.all(_playerSpacing),
                child: Align(
                  alignment: Alignment.topLeft,
                  child: SizedBox(
                    width:
                        columns * playerWidth + (columns - 1) * _playerSpacing,
                    child: Wrap(
                      spacing: _playerSpacing,
                      runSpacing: _playerSpacing,
                      children: [
                        for (final player in selected)
                          SizedBox(
                            width: playerWidth,
                            child: PlayerDetails(
                              player: player,
                              showManagementActions: false,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
