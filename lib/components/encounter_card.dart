// Summary card and detail panel used when browsing saved encounters.
//
// Encounter actions are injected by the page so this component remains
// independent of database writes and route management.
import 'package:flutter/material.dart';
import 'package:gmdex/components/notes_drawer.dart';
import 'package:gmdex/models/combat.dart';
import 'package:gmdex/theme/apptheme.dart';

class EncounterCard extends StatelessWidget {
  /// Shows an encounter name, participant count, and selection state.
  const EncounterCard({
    super.key,
    required this.encounter,
    this.selected = false,
    this.onTap,
  });

  final SavedEncounter encounter;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.spacingSmall),
      child: ListTile(
        selected: selected,
        onTap: onTap,
        tileColor: AppColors.cardBackground,
        selectedTileColor: AppColors.cardSelected,
        selectedColor: AppColors.accent,
        title: Text(
          encounter.name,
          style: Theme.of(context).textTheme.bodySmall,
        ),
        subtitle: Text(
          '${encounter.combatantCount} combatants',
          style: Theme.of(context).textTheme.labelSmall,
        ),
      ),
    );
  }
}

class EncounterDetails extends StatelessWidget {
  /// Shows encounter metadata and the actions available for that encounter.
  const EncounterDetails({
    super.key,
    required this.encounter,
    this.onStartPressed,
    this.onEditPressed,
    this.onCopyPressed,
    this.onDeletePressed,
    this.onNotesPressed,
    this.onCompletePressed,
  });

  final SavedEncounter encounter;
  final VoidCallback? onStartPressed;
  final VoidCallback? onEditPressed;
  final VoidCallback? onCopyPressed;
  final VoidCallback? onDeletePressed;
  final VoidCallback? onNotesPressed;
  final VoidCallback? onCompletePressed;

  @override
  Widget build(BuildContext context) {
    const topButtonWidth = 110.0;

    return SingleChildScrollView(
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.cardSelected,
          borderRadius: BorderRadius.circular(AppSpacing.cornerRadiusMedium),
        ),
        padding: const EdgeInsets.all(AppSpacing.spacingMedium),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: AppSpacing.spacingMedium,
              runSpacing: AppSpacing.spacingMedium,
              children: [
                SizedBox(
                  width: topButtonWidth,
                  child: ElevatedButton(
                    onPressed: encounter.isComplete ? null : onStartPressed,
                    child: Text(
                      'Start',
                      style: Theme.of(context).textTheme.bodyLarge,
                    ),
                  ),
                ),
                SizedBox(
                  width: topButtonWidth,
                  child: ElevatedButton(
                    onPressed: onEditPressed,
                    child: Text(
                      encounter.isComplete ? 'View' : 'Edit',
                      style: Theme.of(context).textTheme.bodyLarge,
                    ),
                  ),
                ),
                SizedBox(
                  width: topButtonWidth,
                  child: ElevatedButton(
                    onPressed: onCopyPressed,
                    child: Text(
                      'Copy',
                      style: Theme.of(context).textTheme.bodyLarge,
                    ),
                  ),
                ),
                SizedBox(
                  width: topButtonWidth,
                  child: ElevatedButton(
                    onPressed: onDeletePressed,
                    child: Text(
                      'Delete',
                      style: Theme.of(context).textTheme.bodyLarge,
                    ),
                  ),
                ),
                if (onNotesPressed != null)
                  SizedBox(
                    width: topButtonWidth,
                    child: ElevatedButton(
                      onPressed: onNotesPressed,
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                      ),
                      child: NotesLabel(
                        hasNotes: encounter.notes.trim().isNotEmpty,
                        style: Theme.of(context).textTheme.bodyLarge,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.spacingMedium),
            Text(encounter.name, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: AppSpacing.spacingMedium),
            Text(
              'Players: ${encounter.playerCount}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            Text(
              encounter.playerList.isEmpty
                  ? 'No players'
                  : encounter.playerList,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: encounter.playerList.isEmpty ? null : AppColors.primary),
            ),
            const SizedBox(height: AppSpacing.spacingMedium),
            Text(
              'Creatures: ${encounter.creatureCount}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            if (encounter.creatureSummaries.isEmpty)
              Text(
                encounter.creatureList.isEmpty
                    ? 'No creatures'
                    : encounter.creatureList,
                style: Theme.of(context).textTheme.bodySmall,
              )
            else
              Text.rich(
                TextSpan(
                  children: [
                    for (
                      var index = 0;
                      index < encounter.creatureSummaries.length;
                      index++
                    ) ...[
                      if (index > 0) const TextSpan(text: ', '),
                      TextSpan(
                        text:
                            '${encounter.creatureSummaries[index].name} '
                            '(${encounter.creatureSummaries[index].count})',
                        style: encounter.creatureSummaries[index].isAlly
                            ? const TextStyle(color: AppColors.primary)
                            : null,
                      ),
                    ],
                  ],
                ),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            if (encounter.notes.trim().isNotEmpty) ...[
              const SizedBox(height: AppSpacing.spacingMedium),
              NotesLabel(
                hasNotes: encounter.notes.trim().isNotEmpty,
                style: Theme.of(context).textTheme.titleSmall,
              ),
              Text(
                encounter.notes,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
            const SizedBox(height: AppSpacing.spacingLarge),
            Align(
              alignment: Alignment.centerRight,
              child: SizedBox(
                width: 130,
                child: ElevatedButton(
                  onPressed: onCompletePressed,
                  child: Text(
                    encounter.isComplete ? 'Activate' : 'Complete',
                    style: Theme.of(context).textTheme.bodyLarge,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
