import 'package:apex/data/local_store.dart';
import 'package:apex/theme_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<LocalStore> _store([Map<String, Object> initial = const {}]) async {
  SharedPreferences.setMockInitialValues(initial);
  return LocalStore(await SharedPreferences.getInstance());
}

void main() {
  test('reads the stored value and falls back to the system theme', () async {
    expect(ThemeController(await _store()).mode, ThemeMode.system);
    expect(
      ThemeController(await _store({'theme': 'dark'})).mode,
      ThemeMode.dark,
    );
    expect(
      ThemeController(await _store({'theme': 'light'})).mode,
      ThemeMode.light,
    );
    expect(
      ThemeController(await _store({'theme': 'garbage'})).mode,
      ThemeMode.system,
    );
  });

  test('stores light, dark and auto as the web does', () async {
    final store = await _store();
    final controller = ThemeController(store);
    var notified = 0;
    controller.addListener(() => notified++);

    await controller.setMode(ThemeMode.dark);
    expect(store.theme, 'dark');
    await controller.setMode(ThemeMode.light);
    expect(store.theme, 'light');
    await controller.setMode(ThemeMode.system);
    expect(store.theme, 'auto');
    expect(notified, 3);

    await controller.setMode(ThemeMode.system);
    expect(notified, 3);
  });

  test('keeps the theme when user data is cleared on sign out', () async {
    final store = await _store({'theme': 'dark'});
    await store.clearUserData();
    expect(ThemeController(store).mode, ThemeMode.dark);
  });
}
