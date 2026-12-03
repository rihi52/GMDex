import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gmdex/pages/settings.dart';
import 'package:gmdex/theme/apptheme.dart';
import 'package:gmdex/updates/update_checker.dart';
import 'package:gmdex/updates/update_ui.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  UpdateController controller(
    Future<http.Response> Function(http.Request) handler,
  ) => UpdateController(
    UpdateChecker(
      client: () => MockClient(handler),
      installedVersion: () async => '1.0.0',
    ),
  );

  http.Response response(String tag) => http.Response(
    jsonEncode({'tag_name': tag, 'prerelease': false, 'draft': false}),
    200,
  );

  Future<void> tapVisible(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  testWidgets('updates section appears below print options', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: SettingsPage()));
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(find.text('Updates')).dy,
      greaterThan(tester.getTopLeft(find.text('Print Options')).dy),
    );
  });

  testWidgets('manual checks work with automatic checks disabled', (
    tester,
  ) async {
    final updates = controller((_) async => response('v2.0.0'));
    await tester.pumpWidget(MaterialApp(home: SettingsPage(updates: updates)));
    await tester.pumpAndSettle();
    await tapVisible(tester, find.text('Updates'));
    await tapVisible(tester, find.byType(Switch).first);
    expect(await updates.checker.automaticEnabled(), isFalse);
    await tapVisible(tester, find.text('Check for updates'));
    await tester.pumpAndSettle();
    expect(find.text('Update available'), findsOneWidget);
    expect(find.text('GMDex v2.0.0 is available on GitHub.'), findsOneWidget);
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
  });

  testWidgets('manual check shows up-to-date and failure results', (
    tester,
  ) async {
    var fail = false;
    final updates = controller((_) async {
      if (fail) throw http.ClientException('offline');
      return response('v1.0.0');
    });
    await tester.pumpWidget(MaterialApp(home: SettingsPage(updates: updates)));
    await tester.pumpAndSettle();
    await tapVisible(tester, find.text('Updates'));
    await tapVisible(tester, find.text('Check for updates'));
    await tester.pumpAndSettle();
    expect(find.text('Up to date'), findsOneWidget);
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    fail = true;
    await tapVisible(tester, find.text('Check for updates'));
    await tester.pumpAndSettle();
    expect(find.text('Could not check for updates'), findsOneWidget);
    expect(find.textContaining('internet connection'), findsOneWidget);
  });

  testWidgets('startup check does not block the UI and only runs once', (
    tester,
  ) async {
    final pending = Completer<http.Response>();
    var requests = 0;
    final updates = controller((_) {
      requests++;
      return pending.future;
    });
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: navigator,
        builder: (context, child) => StartupUpdateCheck(
          navigatorKey: navigator,
          controller: updates,
          child: child!,
        ),
        home: const Scaffold(body: Text('Offline features')),
      ),
    );
    await tester.pump();
    expect(find.text('Offline features'), findsOneWidget);
    expect(updates.checking.value, isTrue);
    pending.complete(response('v2.0.0'));
    await tester.pumpAndSettle();
    expect(find.text('Update available'), findsOneWidget);
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    expect(requests, 1);
    expect(
      (await SharedPreferences.getInstance()).getStringList(
        'notifiedUpdateReleases',
      ),
      ['v2.0.0'],
    );
  });

  testWidgets('browser launch failure is displayed', (tester) async {
    final theme = AppTheme.dark();
    final launchResult = Completer<bool>();
    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        home: Builder(
          builder: (context) => Scaffold(
            body: ElevatedButton(
              onPressed: () => showUpdateDialog(
                context,
                const UpdateRelease('v2.0.0'),
                launcher: (_) => launchResult.future,
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(
      DefaultTextStyle.of(tester.element(find.text('Update available'))).style,
      theme.dialogTheme.titleTextStyle,
    );
    expect(
      tester.widget<Text>(find.text('Open release page')).style,
      Theme.of(
        tester.element(find.text('Open release page')),
      ).textTheme.bodyLarge,
    );
    await tester.tap(find.text('Open release page'));
    await tester.pump();
    final action = find.text('Open release page');
    expect(
      tester
          .widget<ElevatedButton>(
            find.widgetWithText(ElevatedButton, 'Open release page'),
          )
          .onPressed,
      isNull,
    );
    expect(
      tester.widget<Text>(action).style?.color,
      Theme.of(tester.element(action)).disabledColor,
    );
    launchResult.complete(false);
    await tester.pumpAndSettle();
    expect(find.text('Could not open the release page.'), findsOneWidget);
  });

  testWidgets('offline startup stays usable without an error dialog', (
    tester,
  ) async {
    final updates = controller(
      (_) async => throw http.ClientException('offline'),
    );
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: navigator,
        builder: (context, child) => StartupUpdateCheck(
          navigatorKey: navigator,
          controller: updates,
          child: child!,
        ),
        home: const Scaffold(body: Text('Offline features')),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Offline features'), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);
    expect(updates.checking.value, isFalse);
  });

  testWidgets('manual button is disabled while a check is in progress', (
    tester,
  ) async {
    final pending = Completer<http.Response>();
    final updates = controller((_) => pending.future);
    await tester.pumpWidget(MaterialApp(home: SettingsPage(updates: updates)));
    await tester.pumpAndSettle();
    await tapVisible(tester, find.text('Updates'));
    await tester.ensureVisible(find.text('Check for updates'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Check for updates'));
    await tester.pump();
    expect(
      tester
          .widget<ElevatedButton>(
            find.widgetWithText(ElevatedButton, 'Checking...'),
          )
          .onPressed,
      isNull,
    );
    pending.complete(response('v1.0.0'));
    await tester.pumpAndSettle();
    expect(find.text('Up to date'), findsOneWidget);
  });
}
