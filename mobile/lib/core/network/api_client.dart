import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:ecosnap/core/config/api_config.dart';

class ApiException implements Exception {
  final String message;
  final int? status;
  ApiException(this.message, [this.status]);

  @override
  String toString() => message;
}

class ApiClient {
  String? token;

  Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        if (token != null) 'Authorization': 'Bearer $token',
      };

  Future<Map<String, dynamic>> get(String path) => _send(
      () => http.get(Uri.parse('${ApiConfig.baseUrl}$path'), headers: _headers));

  Future<Map<String, dynamic>> post(String path, Map<String, dynamic> body) => _send(
      () => http.post(Uri.parse('${ApiConfig.baseUrl}$path'),
          headers: _headers, body: jsonEncode(body)));

  Future<Map<String, dynamic>> _send(Future<http.Response> Function() request) async {
    try {
      final res = await request().timeout(const Duration(seconds: 15));
      final data = res.body.isEmpty
          ? <String, dynamic>{}
          : jsonDecode(res.body) as Map<String, dynamic>;
      if (res.statusCode >= 200 && res.statusCode < 300) return data;
      throw ApiException(_errorMessage(data), res.statusCode);
    } on ApiException {
      rethrow;
    } catch (_) {
      throw ApiException('Cannot reach the server. Check your connection.');
    }
  }

  String _errorMessage(Map<String, dynamic> data) {
    final details = data['details'];
    if (details is List && details.isNotEmpty) {
      return details.first['message'].toString();
    }
    return (data['error'] ?? 'Something went wrong').toString();
  }
}