import 'package:flutter/foundation.dart';
import 'package:ecosnap/core/network/api_client.dart';
import 'package:ecosnap/core/storage/token_storage.dart';
import 'package:ecosnap/shared/models/app_user.dart';
import 'package:ecosnap/features/notifications/push_service.dart';

enum AuthStatus { checking, signedOut, signedIn }

class AuthProvider extends ChangeNotifier {
  final ApiClient api;
  final TokenStorage _storage = TokenStorage();

  AuthProvider({ApiClient? api}) : api = api ?? ApiClient();

  AuthStatus status = AuthStatus.checking;
  AppUser? user;

  Future<void> init() async {
    final saved = await _storage.read();
    if (saved == null) {
      status = AuthStatus.signedOut;
    } else {
      api.token = saved;
      try {
        final data = await api.get('/auth/me');
        user = AppUser.fromJson(data['user']);
        if (!kIsWeb && user!.isAdmin) {
          await _clear();
        } else {
          status = AuthStatus.signedIn;
          PushService.instance.start(api);
        }
      } on ApiException {
        await _clear();
      }
    }
    notifyListeners();
  }

  Future<void> refreshUser() async {
    try {
      final data = await api.get('/auth/me');
      user = AppUser.fromJson(data['user']);
      notifyListeners();
    } on ApiException catch (e) {
      if (e.status == 401) await logout();
    }
  }

Future<void> login(String email, String password, {bool adminOnly = false}) async {
  final data = await api.post('/auth/login', {'email': email, 'password': password});
  if (!kIsWeb && data['user']['role'] == 'admin') {
    throw ApiException('Administrators log in on the website, not in the phone app', 403);
  }
  if (adminOnly && data['user']['role'] != 'admin') {
    throw ApiException('This account is not an administrator', 403);
  }
  await _startSession(data);
}

  Future<void> register(String name, String email, String password) async {
    await api.post('/auth/register', {'name': name, 'email': email, 'password': password});
  }

  Future<void> verifyEmail(String email, String code) async {
    final data = await api.post('/auth/verify-email', {'email': email, 'code': code});
    await _startSession(data);
  }

  Future<void> resendVerification(String email) async {
    await api.post('/auth/resend-verification', {'email': email});
  }

  static bool isNotVerified(ApiException e) => e.status == 403 && e.message.startsWith('Please confirm your email');

  Future<void> logout() async {
    await PushService.instance.stop(api);
    await _clear();
    notifyListeners();
  }

  Future<void> _startSession(Map<String, dynamic> data) async {
    api.token = data['token'] as String;
    await _storage.save(api.token!);
    user = AppUser.fromJson(data['user']);
    status = AuthStatus.signedIn;
    notifyListeners();
    PushService.instance.start(api);
  }

  Future<void> _clear() async {
    api.token = null;
    await _storage.clear();
    user = null;
    status = AuthStatus.signedOut;
  }
}