import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:gmdex/updates/update_checker.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

String release(String tag, {bool prerelease = false, bool draft = false}) =>
    jsonEncode({'tag_name': tag, 'prerelease': prerelease, 'draft': draft});

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  UpdateChecker checkerFor(
    Future<http.Response> Function(http.Request) handler, {
    String installed = '1.3.1',
    DateTime Function()? clock,
    Duration timeout = const Duration(seconds: 10),
  }) => UpdateChecker(
    client: () => MockClient(handler),
    installedVersion: () async => installed,
    clock: clock,
    timeout: timeout,
  );

  test('compares semantic versions without build metadata', () async {
    for (final (installed, tag, newer) in [
      ('1.3.1+20', 'v1.3.1+99', false),
      ('1.3.1', 'v1.4.0', true),
      ('1.4.0', 'v1.3.1', false),
      ('1.4.0-beta.1', 'v1.4.0', true),
      ('1.10.0', 'v1.9.9', false),
    ]) {
      final checker = checkerFor(
        (_) async => http.Response(release(tag), 200),
        installed: installed,
      );
      expect(await checker.check() != null, newer, reason: '$installed $tag');
    }
  });

  test('reports invalid, prerelease, HTTP, and network responses', () async {
    for (final response in [
      http.Response('not json', 200),
      http.Response(release('v2.0.0', prerelease: true), 200),
      http.Response(release('v2.0.0', draft: true), 200),
      http.Response(release('v2.0.0-beta'), 200),
      http.Response(release('not-a-version'), 200),
      http.Response(release('v2.0.0+../../bad'), 200),
      http.Response('', 403),
    ]) {
      expect(
        checkerFor((_) async => response).check(),
        throwsA(isA<UpdateCheckException>()),
      );
    }
    expect(
      checkerFor((_) async => throw http.ClientException('offline')).check(),
      throwsA(isA<UpdateCheckException>()),
    );
    expect(
      checkerFor(
        (_) => Completer<http.Response>().future,
        timeout: const Duration(milliseconds: 5),
      ).check(),
      throwsA(isA<UpdateCheckException>()),
    );
    expect(
      checkerFor(
        (_) async => http.Response(release('v2.0.0'), 200),
        installed: '',
      ).check(),
      throwsA(isA<UpdateCheckException>()),
    );
  });

  test(
    'throttles successful automatic checks and notifies once per release',
    () async {
      var now = DateTime.utc(2026, 1, 1);
      var tag = 'v2.0.0';
      var requests = 0;
      final checker = checkerFor((_) async {
        requests++;
        return http.Response(release(tag), 200);
      }, clock: () => now);
      final first = await checker.automaticCheck();
      expect(first?.tag, tag);
      await checker.markNotified(first!);
      expect(await checker.automaticCheck(), isNull);
      expect(requests, 1);
      now = now.add(const Duration(hours: 23, minutes: 59));
      expect(await checker.automaticCheck(), isNull);
      expect(requests, 1);
      now = now.add(const Duration(minutes: 1));
      expect(await checker.automaticCheck(), isNull);
      expect(requests, 2);
      tag = 'v2.1.0';
      now = now.add(const Duration(hours: 24));
      final next = await checker.automaticCheck();
      expect(next?.tag, tag);
      await checker.markNotified(next!);
      tag = 'v2.0.0';
      now = now.add(const Duration(days: 1));
      expect(await checker.automaticCheck(), isNull);
      await checker.setAutomaticEnabled(false);
      now = now.add(const Duration(days: 1));
      expect(await checker.automaticCheck(), isNull);
      expect(requests, 4);
      expect((await checker.check())?.tag, tag);
    },
  );

  test('failed automatic check retries at next startup', () async {
    var requests = 0;
    final checker = checkerFor((_) async {
      requests++;
      if (requests == 1) throw http.ClientException('offline');
      return http.Response(release('v2.0.0'), 200);
    });
    await expectLater(
      checker.automaticCheck(),
      throwsA(isA<UpdateCheckException>()),
    );
    expect((await checker.automaticCheck())?.tag, 'v2.0.0');
    expect(requests, 2);
  });
}
