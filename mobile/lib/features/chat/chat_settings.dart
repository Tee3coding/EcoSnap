import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ChatSettings {
  static final enabled = ValueNotifier<bool>(true);

  static final suppressed = ValueNotifier<int>(0);

  static String _key(int? userId) => 'chat_enabled_$userId';

  static Future<void> load(int? userId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      enabled.value = prefs.getBool(_key(userId)) ?? true;
    } catch (_) {
      enabled.value = true;
    }
  }

  static Future<void> setEnabled(int? userId, bool value) async {
    enabled.value = value;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_key(userId), value);
    } catch (_) {
    }
  }

  static void suppress() => _afterFrame(() => suppressed.value++);
  static void release() => _afterFrame(() => suppressed.value = suppressed.value > 0 ? suppressed.value - 1 : 0);

  static void _afterFrame(VoidCallback change) {
    WidgetsBinding.instance
      ..addPostFrameCallback((_) => change())
      ..scheduleFrame();
  }
}
