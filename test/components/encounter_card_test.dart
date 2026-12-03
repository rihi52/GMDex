import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gmdex/components/encounter_card.dart';
import 'package:gmdex/models/combat.dart';
import 'package:gmdex/theme/apptheme.dart';

void main() {
  testWidgets('ally creature names use the primary color', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: EncounterDetails(
            encounter: SavedEncounter(
              id: 1,
              name: 'Encounter',
              notes: '',
              playerCount: 0,
              creatureCount: 2,
              creatureSummaries: const [
                EncounterCreatureSummary(
                  name: 'Goblin',
                  count: 1,
                  isAlly: true,
                ),
                EncounterCreatureSummary(name: 'Wolf', count: 1, isAlly: false),
              ],
            ),
          ),
        ),
      ),
    );

    final creatureList = find.byWidgetPredicate(
      (widget) =>
          widget is RichText &&
          widget.text.toPlainText() == 'Goblin (1), Wolf (1)',
    );
    final text = tester.widget<RichText>(creatureList).text as TextSpan;
    final creatureSpans = <TextSpan>[];
    void collectTextSpans(InlineSpan span) {
      if (span is TextSpan) {
        if (span.text != null) creatureSpans.add(span);
        for (final child in span.children ?? const <InlineSpan>[]) {
          collectTextSpans(child);
        }
      }
    }

    collectTextSpans(text);
    expect(creatureSpans[0].style?.color, AppColors.primary);
    expect(creatureSpans[1].style?.color, isNull);
  });

  testWidgets('completion button is aligned to the card right edge', (
    tester,
  ) async {
    for (final isComplete in [false, true]) {
      var pressed = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 500,
                child: EncounterDetails(
                  encounter: SavedEncounter(
                    id: 1,
                    name: 'Encounter',
                    notes: '',
                    playerCount: 0,
                    creatureCount: 0,
                    isComplete: isComplete,
                  ),
                  onCompletePressed: () => pressed = true,
                ),
              ),
            ),
          ),
        ),
      );

      final card = find.descendant(
        of: find.byType(EncounterDetails),
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is Container &&
              widget.decoration is BoxDecoration &&
              (widget.decoration as BoxDecoration).color ==
                  AppColors.cardSelected,
        ),
      );
      final button = find.widgetWithText(
        ElevatedButton,
        isComplete ? 'Activate' : 'Complete',
      );
      expect(
        tester.getRect(button).right,
        tester.getRect(card).right - AppSpacing.spacingMedium,
      );
      await tester.tap(button);
      expect(pressed, isTrue);
    }
  });
}
