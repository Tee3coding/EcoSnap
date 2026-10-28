import 'dart:async';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:ecosnap/core/network/api_client.dart';
import 'package:ecosnap/firebase_options.dart';

// Push notifications are only set up for the Android app, never for the website
class PushService {
  PushService._();
  static final PushService instance = PushService._();

  static bool get supported => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  final _foreground = StreamController<RemoteMessage>.broadcast();
  Stream<RemoteMessage> get foreground => _foreground.stream;

  String? _token;
  StreamSubscription<String>? _refreshSub;
  StreamSubscription<RemoteMessage>? _messageSub;

  Future<void> start(ApiClient api) async {
    if (!supported) return;
    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
      }
      final messaging = FirebaseMessaging.instance;
      await messaging.requestPermission(); // Android 13+ asks the user

      final token = await messaging.getToken();
      if (token != null) {
        _token = token;
        await _register(api, token);
      }

      await _refreshSub?.cancel();
      _refreshSub = messaging.onTokenRefresh.listen((t) {
        _token = t;
        _register(api, t);
      });

      await _messageSub?.cancel();
      _messageSub = FirebaseMessaging.onMessage.listen(_foreground.add);
    } catch (e) {
      debugPrint('Push notifications are not available: $e');
    }
  }

  Future<void> _register(ApiClient api, String token) async {
    try {
      await api.post('/me/device-token', {'token': token, 'platform': 'android'});
    } catch (e) {
      debugPrint('Could not register the device token: $e');
    }
  }

  // Called on logout, before the login token is cleared
  Future<void> stop(ApiClient api) async {
    await _refreshSub?.cancel();
    await _messageSub?.cancel();
    _refreshSub = null;
    _messageSub = null;
    final token = _token;
    _token = null;
    if (token == null) return;
    try {
      await api
          .post('/me/device-token/remove', {'token': token})
          .timeout(const Duration(seconds: 3));
    } catch (_) {
      // Offline or already signed out: the server also removes dead tokens itself
    }
  }
}