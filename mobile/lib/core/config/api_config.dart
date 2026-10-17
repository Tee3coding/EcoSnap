import 'package:flutter/foundation.dart' show kIsWeb;

class ApiConfig {
  // Chrome uses localhost; the Android emulator reaches your PC at 10.0.2.2.
  // On a real phone, use your PC's Wi-Fi IP, for example http://192.168.1.5:3000/api
  static String get baseUrl =>
      kIsWeb ? 'http://localhost:3000/api' : 'http://10.0.2.2:3000/api';
}