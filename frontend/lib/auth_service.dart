
import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import 'api_config.dart';

class AuthService {
  static final String baseUrl = ApiConfig.baseUrl;

  static const FlutterSecureStorage _storage =
      FlutterSecureStorage();

  static const String _tokenKey = 'projectshield_access_token';

  static Future<Map<String, dynamic>> register({
    required String fullName,
    required String email,
    required String password,
  }) async {
    final response = await http
        .post(
          Uri.parse('$baseUrl/auth/register'),
          headers: {
            'Content-Type': 'application/json',
          },
          body: jsonEncode({
            'full_name': fullName.trim(),
            'email': email.trim().toLowerCase(),
            'password': password,
          }),
        )
        .timeout(const Duration(seconds: 30));

    final data = _decodeResponse(response);

    if (response.statusCode == 201 &&
        data['status'] == 'success') {
      return Map<String, dynamic>.from(data['user']);
    }

    throw Exception(
      data['message'] ?? 'Registration failed.',
    );
  }

  static Future<Map<String, dynamic>> login({
    required String email,
    required String password,
  }) async {
    final response = await http
        .post(
          Uri.parse('$baseUrl/auth/login'),
          headers: {
            'Content-Type': 'application/json',
          },
          body: jsonEncode({
            'email': email.trim().toLowerCase(),
            'password': password,
          }),
        )
        .timeout(const Duration(seconds: 30));

    final data = _decodeResponse(response);

    if (response.statusCode == 200 &&
        data['status'] == 'success') {
      final token = data['token'];

      if (token is! String || token.isEmpty) {
        throw Exception('The server did not return an access token.');
      }

      await _storage.write(
        key: _tokenKey,
        value: token,
      );

      return Map<String, dynamic>.from(data['user']);
    }

    throw Exception(
      data['message'] ?? 'Login failed.',
    );
  }

  static Future<Map<String, dynamic>?> restoreSession() async {
    final token = await _storage.read(key: _tokenKey);

    if (token == null || token.isEmpty) {
      return null;
    }

    try {
      final response = await http
          .get(
            Uri.parse('$baseUrl/auth/me'),
            headers: {
              'Authorization': 'Bearer $token',
              'Content-Type': 'application/json',
            },
          )
          .timeout(const Duration(seconds: 20));

      final data = _decodeResponse(response);

      if (response.statusCode == 200 &&
          data['status'] == 'success') {
        return Map<String, dynamic>.from(data['user']);
      }

      await logout();
      return null;
    } catch (_) {
      // Keep the token if the server is temporarily unreachable.
      // The user can retry when the backend becomes available.
      rethrow;
    }
  }

  static Future<Map<String, dynamic>> getUserProfile() async {
    final token = await getToken();
    if (token == null || token.isEmpty) {
      throw Exception('Please sign in again to load your profile.');
    }
    final response = await http.get(
      Uri.parse('$baseUrl/auth/profile'),
      headers: {'Authorization': 'Bearer $token'},
    ).timeout(const Duration(seconds: 25));
    final data = _decodeResponse(response);
    if (response.statusCode == 200 && data['status'] == 'success') {
      return Map<String, dynamic>.from(data['profile']);
    }
    throw Exception(data['message'] ?? 'Unable to load your profile.');
  }

  static Future<Map<String, dynamic>> saveUserProfile({
    required String course,
    required String studyYear,
    required String college,
    required bool hasProjectExperience,
    required List<String> skills,
    required String preferredProjectRole,
  }) async {
    final token = await getToken();
    if (token == null || token.isEmpty) {
      throw Exception('Please sign in again to save your profile.');
    }
    final response = await http.put(
      Uri.parse('$baseUrl/auth/profile'),
      headers: {
        'Authorization': 'Bearer $token',
        'Content-Type': 'application/json',
      },
      body: jsonEncode({
        'course': course,
        'study_year': studyYear,
        'college': college.trim(),
        'has_project_experience': hasProjectExperience,
        'skills': skills,
        'preferred_project_role': preferredProjectRole,
      }),
    ).timeout(const Duration(seconds: 30));
    final data = _decodeResponse(response);
    if (response.statusCode == 200 && data['status'] == 'success') {
      return Map<String, dynamic>.from(data['profile']);
    }
    throw Exception(data['message'] ?? 'Unable to save your profile.');
  }

  static Future<String?> getToken() async {
    return _storage.read(key: _tokenKey);
  }

  static Future<void> logout() async {
    await _storage.delete(key: _tokenKey);
  }

  static Map<String, dynamic> _decodeResponse(
    http.Response response,
  ) {
    try {
      final decoded = jsonDecode(response.body);

      if (decoded is Map<String, dynamic>) {
        return decoded;
      }

      throw Exception('Unexpected server response.');
    } catch (_) {
      throw Exception(
        'Unable to understand the server response '
        '(HTTP ${response.statusCode}).',
      );
    }
  }
}
