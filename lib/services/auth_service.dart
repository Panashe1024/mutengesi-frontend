import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import '../constants/api_constants.dart';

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

  // Create owner (step 3)
  Future<Map<String, dynamic>> createOwner({
    required String firstName,
    required String lastName,
    required String email,
    required String phone1,
    String? phone2,
  }) async {
    final token = await getToken();
    if (token == null) throw Exception('Not authenticated');

    final response = await http.post(
      Uri.parse(ApiConstants.owners),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode({
        'first_name': firstName,
        'last_name': lastName,
        'email': email,
        'phone1': phone1,
        if (phone2 != null) 'phone2': phone2,
      }),
    );

    return _handleResponse(response);
  }

  // Create business (step 4)
  Future<Map<String, dynamic>> createBusiness({
    required String businessName,
    required String ownerEmail,
    String? email,
    String? phone,
    String? website,
    required String country,
  }) async {
    final token = await getToken();
    if (token == null) throw Exception('Not authenticated');

    final Map<String, dynamic> body = {
      'business_name': businessName,
      'owner_email': ownerEmail,
      'country': country,
    };
    if (email != null && email.isNotEmpty) body['email'] = email;
    if (phone != null && phone.isNotEmpty) body['phone'] = phone;
    if (website != null && website.isNotEmpty) body['website'] = website;

    final response = await http.post(
      Uri.parse(ApiConstants.business),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode(body),
    );

    return _handleResponse(response);
  }

  Future<Map<String, dynamic>> createBranch({
  required String branchId,
  required String businessReference,
  required String branchName,
  required String branchCode,
  required String ownerEmail,
  String? address,
  String? city,
  String? suburb,
  String? province,
  String? country,
  String? phoneNumber,
  String? emailAddress,
  required String branchType,
  required int numberOfEmployees,
}) async {
  final token = await getToken();
  if (token == null) throw Exception('Not authenticated');

  final Map<String, dynamic> body = {
    'branch_id': branchId,
    'business_reference': businessReference,
    'branch_name': branchName,
    'branch_code': branchCode,
    'owner_email': ownerEmail,
    'branch_type': branchType,
    'number_of_employees': numberOfEmployees,
  };
  if (address != null && address.isNotEmpty) body['address'] = address;
  if (city != null && city.isNotEmpty) body['city'] = city;
  if (suburb != null && suburb.isNotEmpty) body['suburb'] = suburb;
  if (province != null && province.isNotEmpty) body['province'] = province;
  if (country != null && country.isNotEmpty) body['country'] = country;
  if (phoneNumber != null && phoneNumber.isNotEmpty) body['phone_number'] = phoneNumber;
  if (emailAddress != null && emailAddress.isNotEmpty) body['email_address'] = emailAddress;

  final response = await http.post(
    Uri.parse(ApiConstants.branches),
    headers: {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $token',
    },
    body: jsonEncode(body),
  );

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