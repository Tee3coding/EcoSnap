import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Whether the floating assistant button is shown, and which screens ask for it to be hidden.
class ChatSettings {
  // the "Recycling assistant" switch in Profile (saved per account on the phone)
  static final enabled = ValueNotifier<bool>(true);

  // screens that need the whole page (for example the camera) add themselves here while they are open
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
      // it just is not remembered
    }
  }

  // Called from initState and dispose. The change waits for the end of the frame, so it never
  // rebuilds the button in the middle of building or tearing down a screen.
  static void suppress() => _afterFrame(() => suppressed.value++);
  static void release() => _afterFrame(() => suppressed.value = suppressed.value > 0 ? suppressed.value - 1 : 0);

  static void _afterFrame(VoidCallback change) {
    WidgetsBinding.instance
      ..addPostFrameCallback((_) => change())
      ..scheduleFrame(); // an idle app would otherwise wait for the next frame
  }
}
