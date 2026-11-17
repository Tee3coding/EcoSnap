import 'dart:async';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:ecosnap/core/network/api_client.dart';
import 'package:ecosnap/firebase_options.dart';

class PushService {
  PushService._();
  static final PushService instance = PushService._();

  static bool get supported => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  final _foreground = StreamController<RemoteMessage>.broadcast();
  Stream<RemoteMessage> get foreground => _foreground.stream;

  final _opened = StreamController<RemoteMessage>.broadcast();
  Stream<RemoteMessage> get opened => _opened.stream;
  RemoteMessage? pendingOpen;

  String? _token;
  StreamSubscription<String>? _refreshSub;
  StreamSubscription<RemoteMessage>? _messageSub;
  StreamSubscription<RemoteMessage>? _openedSub;

  Future<void> start(ApiClient api) async {
    if (!supported) return;
    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
      }
      final messaging = FirebaseMessaging.instance;
      await messaging.requestPermission();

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

      await _openedSub?.cancel();
      _openedSub = FirebaseMessaging.onMessageOpenedApp.listen(_opened.add);
      pendingOpen ??= await messaging.getInitialMessage();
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

  Future<void> stop(ApiClient api) async {
    await _refreshSub?.cancel();
    await _messageSub?.cancel();
    await _openedSub?.cancel();
    _refreshSub = null;
    _messageSub = null;
    _openedSub = null;
    pendingOpen = null;
    final token = _token;
    _token = null;
    if (token == null) return;
    try {
      await api
          .post('/me/device-token/remove', {'token': token})
          .timeout(const Duration(seconds: 3));
    } catch (_) {
    }
  }
}