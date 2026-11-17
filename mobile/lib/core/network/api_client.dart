import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart' show MediaType;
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
        // the server refuses administrator logins that come from the phone app
        'X-Client': kIsWeb ? 'web' : 'mobile',
        if (token != null) 'Authorization': 'Bearer $token',
      };

  Uri _uri(String path) => Uri.parse('${ApiConfig.baseUrl}$path');

  Future<Map<String, dynamic>> get(String path) =>
      _send(() => http.get(_uri(path), headers: _headers));

  Future<Map<String, dynamic>> post(String path, Map<String, dynamic> body) =>
      _send(() => http.post(_uri(path), headers: _headers, body: jsonEncode(body)));

  Future<Map<String, dynamic>> patch(String path, Map<String, dynamic> body) =>
      _send(() => http.patch(_uri(path), headers: _headers, body: jsonEncode(body)));

  Future<Map<String, dynamic>> delete(String path) =>
      _send(() => http.delete(_uri(path), headers: _headers));

  // Sends one file as multipart/form-data (waste photos, post photos, profile pictures)
  Future<Map<String, dynamic>> uploadFile(
    String path, {
    required String field,
    required List<int> bytes,
    required String filename,
    required MediaType contentType,
    Map<String, String> fields = const {},
    String method = 'POST',
  }) {
    return _send(() async {
      final request = http.MultipartRequest(method, _uri(path));
      request.headers['X-Client'] = kIsWeb ? 'web' : 'mobile';
      if (token != null) request.headers['Authorization'] = 'Bearer $token';
      request.fields.addAll(fields);
      request.files.add(http.MultipartFile.fromBytes(field, bytes,
          filename: filename, contentType: contentType));
      return http.Response.fromStream(await request.send());
    }, timeout: const Duration(seconds: 90));
  }

  // Downloads raw bytes (used for private photos)
  Future<Uint8List> getBytes(String path) async {
    try {
      final res = await http
          .get(_uri(path), headers: {if (token != null) 'Authorization': 'Bearer $token'})
          .timeout(const Duration(seconds: 30));
      if (res.statusCode == 200) return res.bodyBytes;
      throw ApiException('Could not load the file', res.statusCode);
    } on ApiException {
      rethrow;
    } on TimeoutException {
      throw ApiException('The file took too long to load.');
    } catch (_) {
      throw ApiException('Cannot reach the server. Check your connection.');
    }
  }

  Future<Map<String, dynamic>> _send(
    Future<http.Response> Function() request, {
    Duration timeout = const Duration(seconds: 15),
  }) async {
    try {
      final res = await request().timeout(timeout);
      final data = res.body.isEmpty
          ? <String, dynamic>{}
          : jsonDecode(res.body) as Map<String, dynamic>;
      if (res.statusCode >= 200 && res.statusCode < 300) return data;
      throw ApiException(_errorMessage(data), res.statusCode);
    } on ApiException {
      rethrow;
    } on TimeoutException {
      throw ApiException('The server took too long to respond. Please try again.');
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
