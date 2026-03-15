import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import '../constants/api_constants.dart';
import '../models/user.dart';

class AuthService {
  static final AuthService _instance = AuthService._internal();
  factory AuthService() => _instance;
  AuthService._internal();

  final _storage = const FlutterSecureStorage();
  static const _tokenKey = 'auth_token';

  // Save token
  Future<void> saveToken(String token) async {
    await _storage.write(key: _tokenKey, value: token);
  }

  // Get token
  Future<String?> getToken() async {
    return await _storage.read(key: _tokenKey);
  }

  // Delete token (logout)
  Future<void> deleteToken() async {
    await _storage.delete(key: _tokenKey);
  }

  // Register
  Future<Map<String, dynamic>> register({
    required String email,
    required String password,
    required String passwordConfirmation,
  }) async {
    final response = await http.post(
      Uri.parse(ApiConstants.register),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'email': email,
        'password': password,
        'password_confirmation': passwordConfirmation,
      }),
    );

    return _handleResponse(response);
  }

  // Verify OTP
  Future<Map<String, dynamic>> verifyOtp({
    required String email,
    required String otp,
  }) async {
    final response = await http.post(
      Uri.parse(ApiConstants.verifyOtp),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'email': email,
        'otp': otp,
      }),
    );

    final result = _handleResponse(response);
    if (result['success'] && result['data']?['token'] != null) {
      await saveToken(result['data']['token']);
    }
    return result;
  }

  // Resend OTP
  Future<Map<String, dynamic>> resendOtp({required String email}) async {
    final response = await http.post(
      Uri.parse(ApiConstants.resendOtp),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'email': email}),
    );

    return _handleResponse(response);
  }

  // Login
  Future<Map<String, dynamic>> login({
    required String email,
    required String password,
  }) async {
    final response = await http.post(
      Uri.parse(ApiConstants.login),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'email': email,
        'password': password,
      }),
    );

    final result = _handleResponse(response);
    if (result['success'] && result['data']?['token'] != null) {
      await saveToken(result['data']['token']);
    }
    return result;
  }

  // Get current user (protected)
  Future<Map<String, dynamic>> getCurrentUser() async {
    final token = await getToken();
    if (token == null) throw Exception('Not authenticated');

    final response = await http.get(
      Uri.parse(ApiConstants.me),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
    );

    return _handleResponse(response);
  }

  // Logout
  Future<Map<String, dynamic>> logout() async {
    final token = await getToken();
    if (token == null) return {'success': true, 'message': 'Already logged out'};

    final response = await http.post(
      Uri.parse(ApiConstants.logout),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
    );

    await deleteToken(); // Always clear token locally
    return _handleResponse(response);
  }

  // Handle API response according to your backend format
  Map<String, dynamic> _handleResponse(http.Response response) {
    try {
      final Map<String, dynamic> jsonResponse = jsonDecode(response.body);

      if (response.statusCode >= 200 && response.statusCode < 300) {
        return jsonResponse;
      } else {
        // Extract the first validation error message if available
        String errorMessage = jsonResponse['message'] ?? 'Something went wrong';
        if (jsonResponse['errors'] != null && jsonResponse['errors'].isNotEmpty) {
          final errors = jsonResponse['errors'] as Map<String, dynamic>;
          // Take the first error from any field
          final firstErrorKey = errors.keys.first;
          final firstErrorList = errors[firstErrorKey] as List;
          if (firstErrorList.isNotEmpty) {
            errorMessage = firstErrorList.first.toString();
          }
        }
        return {
          'success': false,
          'message': errorMessage,
          'errors': jsonResponse['errors'] ?? {},
        };
      }
    } catch (e) {
      return {
        'success': false,
        'message': 'Network error or invalid response',
        'errors': {},
      };
    }
  }
}