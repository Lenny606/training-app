import 'package:flutter/material.dart';

import 'data/local_store.dart';

/// Holds the chosen theme and persists it under the same values as the web app.
class ThemeController extends ChangeNotifier {
  ThemeController(this._store) : _mode = themeModeFromStored(_store.theme);

  final LocalStore _store;
  ThemeMode _mode;

  ThemeMode get mode => _mode;

  Future<void> setMode(ThemeMode mode) async {
    if (mode == _mode) return;
    _mode = mode;
    notifyListeners();
    await _store.setTheme(storedThemeValue(mode));
  }
}

/// Anything other than `light` or `dark` means following the system.
ThemeMode themeModeFromStored(String? value) => switch (value) {
  'light' => ThemeMode.light,
  'dark' => ThemeMode.dark,
  _ => ThemeMode.system,
};

String storedThemeValue(ThemeMode mode) => switch (mode) {
  ThemeMode.light => 'light',
  ThemeMode.dark => 'dark',
  ThemeMode.system => 'auto',
};
