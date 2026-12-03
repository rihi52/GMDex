import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:pub_semver/pub_semver.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _automaticKey = 'automaticUpdateChecks';
const _lastCheckKey = 'lastAutomaticUpdateCheck';
const _notifiedKey = 'notifiedUpdateReleases';

bool get updateChecksSupported =>
    // Checks are available on Android and desktop, but not web or iOS.
    !kIsWeb &&
    {
      TargetPlatform.android,
      TargetPlatform.windows,
      TargetPlatform.linux,
      TargetPlatform.macOS,
    }.contains(defaultTargetPlatform);

class UpdateCheckException implements Exception {
  const UpdateCheckException(this.message);

  final String message;

  @override
  String toString() => message;
}

class UpdateRelease {
  const UpdateRelease(this.tag);

  final String tag;

  Uri get url => Uri.https('github.com', '/rihi52/GMDex/releases/tag/$tag');
}

class UpdateChecker {
  UpdateChecker({
    http.Client Function()? client,
    Future<String> Function()? installedVersion,
    DateTime Function()? clock,
    this.timeout = const Duration(seconds: 10),
  }) : _client = client ?? http.Client.new,
       _installedVersion =
           installedVersion ??
           (() async => (await PackageInfo.fromPlatform()).version),
       _clock = clock ?? DateTime.now;

  final http.Client Function() _client;
  final Future<String> Function() _installedVersion;
  final DateTime Function() _clock;
  final Duration timeout;

  // Ask GitHub for its latest stable release, then compare its tag with the
  // version embedded in this installation. A null result means we're current.
  Future<UpdateRelease?> check() async {
    final client = _client();
    try {
      final response = await client
          .get(
            Uri.https('api.github.com', '/repos/rihi52/GMDex/releases/latest'),
            headers: {
              'Accept': 'application/vnd.github+json',
              'X-GitHub-Api-Version': '2022-11-28',
            },
          )
          .timeout(timeout);
      if (response.statusCode != 200) {
        throw UpdateCheckException(
          'GitHub returned HTTP ${response.statusCode}. Please try again later.',
        );
      }

      final Object? json = jsonDecode(response.body);
      if (json is! Map<String, dynamic> ||
          json['draft'] != false ||
          json['prerelease'] != false ||
          json['tag_name'] is! String) {
        throw const UpdateCheckException(
          'GitHub returned invalid release data.',
        );
      }
      final tag = json['tag_name'] as String;
      final releaseVersion = _parseVersion(tag, 'release');
      if (releaseVersion.isPreRelease) {
        throw const UpdateCheckException(
          'GitHub returned a prerelease instead of a stable release.',
        );
      }
      final installed = _parseVersion(await _installedVersion(), 'installed');
      return releaseVersion > installed ? UpdateRelease(tag) : null;
    } on TimeoutException {
      throw const UpdateCheckException('The update check timed out.');
    } on http.ClientException {
      throw const UpdateCheckException(
        'Could not connect to GitHub. Check your internet connection.',
      );
    } on FormatException {
      throw const UpdateCheckException('GitHub returned invalid release data.');
    } finally {
      client.close();
    }
  }

  // Accept both "1.2.3" and "v1.2.3"; ignore build metadata when ordering
  // versions so a build number alone does not count as a newer app release.
  Version _parseVersion(String value, String source) {
    final normalized = value.startsWith('v') ? value.substring(1) : value;
    try {
      Version.parse(normalized);
      return Version.parse(normalized.split('+').first);
    } on FormatException {
      throw UpdateCheckException('The $source version is invalid: $value');
    }
  }

  Future<bool> automaticEnabled() async =>
      (await SharedPreferences.getInstance()).getBool(_automaticKey) ?? true;

  Future<void> setAutomaticEnabled(bool enabled) async {
    final preferences = await SharedPreferences.getInstance();
    if (!await preferences.setBool(_automaticKey, enabled)) {
      throw const UpdateCheckException('Could not save update settings.');
    }
  }

  // Startup checks are opt-out, run at most once per 24 hours, and only return
  // a newer release until that exact tag has already been shown to the user.
  Future<UpdateRelease?> automaticCheck() async {
    final preferences = await SharedPreferences.getInstance();
    if (!(preferences.getBool(_automaticKey) ?? true)) return null;
    final lastText = preferences.getString(_lastCheckKey);
    final last = lastText == null ? null : DateTime.tryParse(lastText);
    if (lastText != null && last == null) {
      debugPrint('Invalid saved update-check time: $lastText');
    }
    final now = _clock().toUtc();
    if (last != null &&
        !last.isAfter(now) &&
        now.difference(last) < const Duration(hours: 24)) {
      return null;
    }
    final release = await check();
    if (!await preferences.setString(_lastCheckKey, now.toIso8601String())) {
      throw const UpdateCheckException('Could not save update-check time.');
    }
    if (release != null &&
        !(preferences.getStringList(_notifiedKey) ?? []).contains(
          release.tag,
        )) {
      return release;
    }
    return null;
  }

  // Remember the release tag so later automatic checks don't show it again.
  Future<void> markNotified(UpdateRelease release) async {
    final preferences = await SharedPreferences.getInstance();
    final notified = preferences.getStringList(_notifiedKey) ?? [];
    if (!notified.contains(release.tag)) notified.add(release.tag);
    if (!await preferences.setStringList(_notifiedKey, notified)) {
      throw const UpdateCheckException(
        'Could not save update notification state.',
      );
    }
  }
}

class UpdateController {
  UpdateController([UpdateChecker? checker])
    : checker = checker ?? UpdateChecker();

  final UpdateChecker checker;
  final ValueNotifier<bool> checking = ValueNotifier(false);

  Future<void> run(Future<void> Function() action) async {
    if (checking.value) return;
    checking.value = true;
    try {
      await action();
    } finally {
      checking.value = false;
    }
  }
}

final updateController = UpdateController();
