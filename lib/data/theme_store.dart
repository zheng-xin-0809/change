import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

abstract interface class ThemeModeStore {
  Future<ThemeMode> read();
  Future<void> write(ThemeMode mode);
}

class LocalThemeModeStore implements ThemeModeStore {
  LocalThemeModeStore({
    SharedPreferencesAsync? preferences,
    this.key = 'theme_mode',
  }) : _preferences = preferences ?? SharedPreferencesAsync();

  final SharedPreferencesAsync _preferences;
  final String key;

  @override
  Future<ThemeMode> read() async {
    final saved = await _preferences.getString(key);
    return ThemeMode.values.firstWhere(
      (mode) => mode.name == saved,
      orElse: () => ThemeMode.system,
    );
  }

  @override
  Future<void> write(ThemeMode mode) => _preferences.setString(key, mode.name);
}
