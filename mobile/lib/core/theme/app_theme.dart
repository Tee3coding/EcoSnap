import 'package:flutter/material.dart';

// One place for the app's look. Light and dark share the same green seed colour.
class AppTheme {
  static const _seed = Colors.green;

  static ThemeData light() =>
      ThemeData(colorSchemeSeed: _seed, brightness: Brightness.light, useMaterial3: true);

  static ThemeData dark() =>
      ThemeData(colorSchemeSeed: _seed, brightness: Brightness.dark, useMaterial3: true);
}
