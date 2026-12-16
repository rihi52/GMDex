import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _sessionModeButtonPreferenceKey = 'sessionModeButtonEnabled';

final sessionModeButtonEnabled = ValueNotifier<bool>(true);

Future<void> loadSessionModeButtonPreference() async {
  final preferences = await SharedPreferences.getInstance();
  sessionModeButtonEnabled.value =
      preferences.getBool(_sessionModeButtonPreferenceKey) ?? true;
}

Future<void> saveSessionModeButtonPreference(bool enabled) async {
  final preferences = await SharedPreferences.getInstance();
  final saved = await preferences.setBool(
    _sessionModeButtonPreferenceKey,
    enabled,
  );
  if (!saved) {
    throw StateError('The Session Mode button setting could not be saved.');
  }
  sessionModeButtonEnabled.value = enabled;
}
