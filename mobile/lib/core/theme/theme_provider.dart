import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Remembers whether the user wants System, Light or Dark and keeps it between launches
class ThemeProvider extends ChangeNotifier {
  static const _key = 'theme_mode';
  ThemeMode mode = ThemeMode.system;

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_key);
      mode = ThemeMode.values.firstWhere((m) => m.name == saved, orElse: () => ThemeMode.system);
      notifyListeners();
    } catch (_) {}
  }

  Future<void> set(ThemeMode value) async {
    mode = value;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, value.name);
    } catch (_) {}
  }
}
