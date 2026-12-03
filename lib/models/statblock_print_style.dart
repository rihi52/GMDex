import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum StatblockPrintStyle { blackAndWhite, gmdexPrintFriendly, decorative }

enum StatblockPrintWidth { narrow, half, full }

const _statblockPrintStylePreferenceKey = 'statblockPrintStyle';
const _statblockPrintWidthPreferenceKey = 'statblockPrintWidth';

final selectedStatblockPrintStyle = ValueNotifier<StatblockPrintStyle>(
  StatblockPrintStyle.gmdexPrintFriendly,
);
final selectedStatblockPrintWidth = ValueNotifier<StatblockPrintWidth>(
  StatblockPrintWidth.full,
);

Future<void> loadStatblockPrintStyle() async {
  final preferences = await SharedPreferences.getInstance();
  final storedValue = preferences.getString(_statblockPrintStylePreferenceKey);
  selectedStatblockPrintStyle.value =
      StatblockPrintStyle.values
          .where((style) => style.name == storedValue)
          .firstOrNull ??
      StatblockPrintStyle.gmdexPrintFriendly;
}

Future<void> saveStatblockPrintStyle(StatblockPrintStyle style) async {
  final preferences = await SharedPreferences.getInstance();
  final saved = await preferences.setString(
    _statblockPrintStylePreferenceKey,
    style.name,
  );
  if (!saved) {
    throw StateError('The statblock print style could not be saved.');
  }
  selectedStatblockPrintStyle.value = style;
}

Future<void> loadStatblockPrintWidth() async {
  final preferences = await SharedPreferences.getInstance();
  final storedValue = preferences.getString(_statblockPrintWidthPreferenceKey);
  selectedStatblockPrintWidth.value =
      StatblockPrintWidth.values
          .where((width) => width.name == storedValue)
          .firstOrNull ??
      StatblockPrintWidth.full;
}

Future<void> saveStatblockPrintWidth(StatblockPrintWidth width) async {
  final preferences = await SharedPreferences.getInstance();
  final saved = await preferences.setString(
    _statblockPrintWidthPreferenceKey,
    width.name,
  );
  if (!saved) {
    throw StateError('The statblock print width could not be saved.');
  }
  selectedStatblockPrintWidth.value = width;
}
