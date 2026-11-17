import 'package:flutter/foundation.dart' show kIsWeb;

class ApiConfig {
  static String get baseUrl =>
      kIsWeb ? 'http://localhost:3000/api' : 'http://10.0.2.2:3000/api';
}