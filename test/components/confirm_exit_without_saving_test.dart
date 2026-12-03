import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gmdex/components/confirm_exit_without_saving.dart';
import 'package:gmdex/theme/apptheme.dart';

void main() {
  for (final (action, expected) in [
    ('Cancel', false),
    ('Exit without saving', true),
    ('Dismiss', false),
  ]) {
    testWidgets('exit confirmation returns $expected for $action', (
      tester,
    ) async {
      bool? result;
      final theme = AppTheme.dark();
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
                onPressed: () async {
                  result = await confirmExitWithoutSaving(context);
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      expect(
        find.text('Changes to this encounter will be lost.'),
        findsOneWidget,
      );
      final title = tester.element(find.text('Exit without saving?'));
      final titleStyle = DefaultTextStyle.of(title).style;
      expect(titleStyle.fontSize, 20);
      expect(titleStyle.fontStyle, FontStyle.italic);
      expect(titleStyle.fontWeight, FontWeight.bold);
      expect(titleStyle.color, AppColors.primary);
      expect(titleStyle.shadows, const [
        Shadow(color: AppColors.appBlack, offset: Offset(1, 1), blurRadius: 2),
      ]);
      for (final label in ['Cancel', 'Exit without saving']) {
        expect(
          tester.widget<Text>(find.text(label)).style,
          Theme.of(title).textTheme.bodyLarge,
        );
      }

      if (action == 'Dismiss') {
        await tester.tapAt(const Offset(10, 10));
      } else {
        await tester.tap(find.text(action));
      }
      await tester.pumpAndSettle();
      expect(result, expected);
    });
  }
}
