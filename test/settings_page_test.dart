import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:gmdex/pages/home_page.dart';
import 'package:gmdex/pages/settings.dart';
import 'package:gmdex/models/session_mode_preference.dart';
import 'package:gmdex/models/turn_highlight_preference.dart';
import 'package:gmdex/theme/apptheme.dart';

void main() {
  Future<void> tapVisible(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    selectedDifficultyCalculator.value = DifficultyCalculatorRuleset.dnd2014;
    selectedStatblockPrintStyle.value = StatblockPrintStyle.gmdexPrintFriendly;
    selectedStatblockPrintWidth.value = StatblockPrintWidth.full;
    sessionModeButtonEnabled.value = true;
    await loadDifficultyCalculatorRuleset();
    await loadStatblockPrintStyle();
    await loadStatblockPrintWidth();
    await loadSessionModeButtonPreference();
    await loadTurnHighlightPreference();
  });

  testWidgets('homepage settings button opens the settings page', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: MyHomePage()));

    await tapVisible(tester, find.text('Settings'));

    expect(find.text('Settings'), findsOneWidget);
  });

  testWidgets('Session Mode button can be hidden from settings', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: MyHomePage()));
    expect(find.text('Session Mode'), findsOneWidget);

    await tapVisible(tester, find.text('Settings'));
    await tapVisible(tester, find.text('Session Mode'));
    expect(sessionModeButtonEnabled.value, isTrue);

    final toggle = find.byType(SwitchListTile);
    expect(tester.widget<SwitchListTile>(toggle).value, isTrue);
    await tester.tap(find.text('Show Session Mode button'));
    await tester.pumpAndSettle();

    expect(sessionModeButtonEnabled.value, isFalse);
    expect(
      (await SharedPreferences.getInstance()).getBool(
        'sessionModeButtonEnabled',
      ),
      isFalse,
    );

    sessionModeButtonEnabled.value = true;
    await loadSessionModeButtonPreference();
    expect(sessionModeButtonEnabled.value, isFalse);

    Navigator.of(tester.element(find.byType(SettingsPage))).pop();
    await tester.pumpAndSettle();
    expect(find.text('Session Mode'), findsNothing);
  });

  testWidgets('About GMDex opens a dialog with an exit button', (tester) async {
    final theme = AppTheme.dark();
    await tester.pumpWidget(
      MaterialApp(theme: theme, home: const SettingsPage()),
    );

    final aboutButton = find.text('About GMDex');
    await tester.scrollUntilVisible(
      aboutButton,
      500,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(aboutButton);
    await tester.pumpAndSettle();

    expect(find.text('About GMDex'), findsOneWidget);
    expect(find.text('GMDex'), findsOneWidget);
    expect(find.text('Exit'), findsOneWidget);
    expect(
      DefaultTextStyle.of(tester.element(find.text('GMDex'))).style,
      theme.dialogTheme.titleTextStyle,
    );

    await tester.tap(find.text('Exit'));
    await tester.pumpAndSettle();
    expect(find.text('Exit'), findsNothing);
  });

  testWidgets('difficulty ruleset selection updates the active setting', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: SettingsPage()));

    await tapVisible(tester, find.text('Combat Options'));
    final fleeMortalsOption = find.textContaining('Flee Mortals');
    await tester.ensureVisible(fleeMortalsOption);
    await tester.pumpAndSettle();
    await tester.tap(fleeMortalsOption);
    await tester.pumpAndSettle();
    expect(
      selectedDifficultyCalculator.value,
      DifficultyCalculatorRuleset.fleeMortals,
    );

    final dndOption = find.textContaining('2014 5e');
    await tester.ensureVisible(dndOption);
    await tester.pumpAndSettle();
    await tester.tap(dndOption);
    await tester.pumpAndSettle();
    expect(
      selectedDifficultyCalculator.value,
      DifficultyCalculatorRuleset.dnd2014,
    );
  });

  testWidgets('difficulty ruleset selection is restored from preferences', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: SettingsPage()));

    await tapVisible(tester, find.text('Combat Options'));
    final fleeMortalsOption = find.textContaining('Flee Mortals');
    await tester.ensureVisible(fleeMortalsOption);
    await tester.pumpAndSettle();
    await tester.tap(fleeMortalsOption);
    await tester.pumpAndSettle();

    selectedDifficultyCalculator.value = DifficultyCalculatorRuleset.dnd2014;
    await loadDifficultyCalculatorRuleset();

    expect(
      selectedDifficultyCalculator.value,
      DifficultyCalculatorRuleset.fleeMortals,
    );
  });

  testWidgets('turn highlighter switch saves and updates its preference', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: SettingsPage()));

    await tapVisible(tester, find.text('Combat Options'));
    final toggle = find.byType(SwitchListTile);
    await tester.scrollUntilVisible(
      toggle,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(tester.widget<SwitchListTile>(toggle).value, isTrue);

    await tester.tap(toggle);
    await tester.pumpAndSettle();

    expect(turnHighlightEnabled.value, isFalse);
    expect(
      (await SharedPreferences.getInstance()).getBool('turnHighlightEnabled'),
      isFalse,
    );
  });

  testWidgets('print style defaults to GMDex Print on first launch', (
    tester,
  ) async {
    selectedStatblockPrintStyle.value = StatblockPrintStyle.decorative;
    await loadStatblockPrintStyle();
    await tester.pumpWidget(const MaterialApp(home: SettingsPage()));

    await tapVisible(tester, find.text('Print Options'));
    expect(
      tester
          .widget<SegmentedButton<StatblockPrintStyle>>(
            find.byType(SegmentedButton<StatblockPrintStyle>),
          )
          .selected,
      {StatblockPrintStyle.gmdexPrintFriendly},
    );
  });

  testWidgets('print style selections are saved and restored', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: SettingsPage()));

    await tapVisible(tester, find.text('Print Options'));
    for (final (label, style) in [
      ('Black & White', StatblockPrintStyle.blackAndWhite),
      ('Decorative', StatblockPrintStyle.decorative),
      ('GMDex Print', StatblockPrintStyle.gmdexPrintFriendly),
    ]) {
      await tapVisible(tester, find.text(label));
      expect(selectedStatblockPrintStyle.value, style);
      expect(
        (await SharedPreferences.getInstance()).getString(
          'statblockPrintStyle',
        ),
        style.name,
      );

      selectedStatblockPrintStyle.value =
          style == StatblockPrintStyle.decorative
          ? StatblockPrintStyle.gmdexPrintFriendly
          : StatblockPrintStyle.decorative;
      await loadStatblockPrintStyle();
      await tester.pumpAndSettle();
      expect(selectedStatblockPrintStyle.value, style);
    }
  });

  testWidgets('print width defaults to Full and persists changes', (
    tester,
  ) async {
    selectedStatblockPrintWidth.value = StatblockPrintWidth.narrow;
    await loadStatblockPrintWidth();
    await tester.pumpWidget(const MaterialApp(home: SettingsPage()));
    await tapVisible(tester, find.text('Print Options'));

    expect(
      tester
          .widget<SegmentedButton<StatblockPrintWidth>>(
            find.byType(SegmentedButton<StatblockPrintWidth>),
          )
          .selected,
      {StatblockPrintWidth.full},
    );
    expect(find.text('Narrow'), findsNothing);
    expect(find.text('Half'), findsNothing);

    for (final (label, width) in [
      ('Compact', StatblockPrintWidth.narrow),
      ('Full', StatblockPrintWidth.full),
    ]) {
      await tapVisible(tester, find.text(label));
      expect(selectedStatblockPrintWidth.value, width);
      expect(
        (await SharedPreferences.getInstance()).getString(
          'statblockPrintWidth',
        ),
        width.name,
      );
      selectedStatblockPrintWidth.value = width == StatblockPrintWidth.narrow
          ? StatblockPrintWidth.full
          : StatblockPrintWidth.narrow;
      await loadStatblockPrintWidth();
      await tester.pumpAndSettle();
      expect(selectedStatblockPrintWidth.value, width);
    }
  });

  test('legacy print widths load as Compact or default to Full', () async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString('statblockPrintWidth', 'narrow');
    await loadStatblockPrintWidth();
    expect(selectedStatblockPrintWidth.value, StatblockPrintWidth.narrow);

    await preferences.setString('statblockPrintWidth', 'half');
    await loadStatblockPrintWidth();
    expect(selectedStatblockPrintWidth.value, StatblockPrintWidth.full);
  });

  testWidgets('settings sections collapse independently and retain state', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: SettingsPage()));

    final sections = {
      'Database': 'Import Bestiary',
      'Combat Options': 'Turn Highlighter',
      'Print Options': 'Default Style',
    };
    for (final section in sections.entries) {
      expect(find.text(section.value), findsNothing);
      await tapVisible(tester, find.text(section.key));
      expect(find.text(section.value), findsOneWidget);
    }

    await tapVisible(tester, find.byType(Switch));
    await tapVisible(tester, find.textContaining('Flee Mortals'));
    await tapVisible(tester, find.text('Black & White'));

    for (final section in sections.entries) {
      final child = find.text(section.value, skipOffstage: false);
      final element = tester.element(child);

      await tapVisible(tester, find.text(section.key));
      expect(find.text(section.value), findsNothing);
      expect(tester.element(child), same(element));
      for (final other in sections.entries.where((e) => e.key != section.key)) {
        expect(find.text(other.key), findsOneWidget);
        expect(find.text(other.value), findsOneWidget);
      }

      await tapVisible(tester, find.text(section.key));
      expect(find.text(section.value), findsOneWidget);
      expect(tester.element(child), same(element));
    }

    expect(tester.widget<Switch>(find.byType(Switch)).value, isFalse);
    expect(
      selectedDifficultyCalculator.value,
      DifficultyCalculatorRuleset.fleeMortals,
    );
    expect(
      selectedStatblockPrintStyle.value,
      StatblockPrintStyle.blackAndWhite,
    );
    expect(
      tester
          .widget<SegmentedButton<DifficultyCalculatorRuleset>>(
            find.byType(SegmentedButton<DifficultyCalculatorRuleset>),
          )
          .selected,
      {DifficultyCalculatorRuleset.fleeMortals},
    );
    expect(
      tester
          .widget<SegmentedButton<StatblockPrintStyle>>(
            find.byType(SegmentedButton<StatblockPrintStyle>),
          )
          .selected,
      {StatblockPrintStyle.blackAndWhite},
    );
    for (final section in sections.entries) {
      await tapVisible(tester, find.text(section.key));
    }
    for (final section in sections.entries) {
      expect(find.text(section.value), findsNothing);
    }
    expect(find.text('About GMDex'), findsOneWidget);
  });

  testWidgets('clearing database data asks for confirmation', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: SettingsPage()));

    await tapVisible(tester, find.text('Database'));
    final clearButton = find.text('Clear Database Data');
    await tester.ensureVisible(clearButton);
    await tester.pumpAndSettle();
    await tester.tap(clearButton);
    await tester.pumpAndSettle();

    expect(find.text('Clear database data?'), findsOneWidget);
    expect(
      find.textContaining('The database tables and structure will remain.'),
      findsOneWidget,
    );

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Clear database data?'), findsNothing);
  });
}
