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

  // ── Token helpers ────────────────────────────────────────────────────────

  Future<void> saveToken(String token) async {
    await _storage.write(key: _tokenKey, value: token);
  }

  Future<String?> getToken() async {
    return await _storage.read(key: _tokenKey);
  }

  Future<void> deleteToken() async {
    await _storage.delete(key: _tokenKey);
  }

  // ── Auth ─────────────────────────────────────────────────────────────────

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

  Future<Map<String, dynamic>> verifyOtp({
    required String email,
    required String otp,
  }) async {
    final response = await http.post(
      Uri.parse(ApiConstants.verifyOtp),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'email': email, 'otp': otp}),
    );
    final result = _handleResponse(response);
    if (result['success'] == true && result['data']?['token'] != null) {
      await saveToken(result['data']['token']);
    }
    return result;
  }

  Future<Map<String, dynamic>> resendOtp({required String email}) async {
    final response = await http.post(
      Uri.parse(ApiConstants.resendOtp),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'email': email}),
    );
    return _handleResponse(response);
  }

  Future<List<String>> fetchCountryCities({required String country}) async {
    try {
      final normalizedCountry = country.trim();
      if (normalizedCountry.isEmpty) return const [];

      final candidates = [normalizedCountry, normalizedCountry.toLowerCase()];

      for (final candidate in candidates) {
        final response = await http
            .post(
              Uri.parse(ApiConstants.countryCities),
              headers: const {
                'Content-Type': 'application/json',
                'Accept': 'application/json',
              },
              body: jsonEncode({'country': candidate}),
            )
            .timeout(const Duration(seconds: 15));

        if (response.statusCode < 200 || response.statusCode >= 300) {
          continue;
        }

        final decodedBody = utf8.decode(response.bodyBytes);
        final body = jsonDecode(decodedBody);
        if (body is! Map<String, dynamic>) continue;
        if (body['error'] == true) continue;

        final data = body['data'];
        if (data is! List) continue;

        final cities = data
            .map((item) => item.toString().trim())
            .where((item) => item.isNotEmpty)
            .toSet()
            .toList()
          ..sort();

        if (cities.isNotEmpty) return cities;
      }

      return const [];
    } catch (_) {
      return const [];
    }
  }

  Future<Map<String, dynamic>> login({
    required String email,
    required String password,
  }) async {
    final response = await http.post(
      Uri.parse(ApiConstants.login),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'email': email, 'password': password}),
    );
    final result = _handleResponse(response);
    if (result['success'] == true && result['data']?['token'] != null) {
      await saveToken(result['data']['token']);
    }
    return result;
  }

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
    await deleteToken();
    return _handleResponse(response);
  }

  // ── Step 3 – Personal details ─────────────────────────────────────────────

  /// Used by both the standalone owner flow and onboarding step 3.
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

  /// Onboarding step 3 – save personal details draft.
  Future<Map<String, dynamic>> savePersonalDetails({
    required String firstName,
    required String lastName,
    required String phone1,
    String? phone2,
  }) async {
    final token = await getToken();
    if (token == null) throw Exception('Not authenticated');
    final response = await http.post(
      Uri.parse(ApiConstants.onboardingPersonal),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode({
        'first_name': firstName,
        'last_name': lastName,
        'phone1': phone1,
        if (phone2 != null) 'phone2': phone2,
      }),
    );
    return _handleResponse(response);
  }

  // ── Step 4 – Business details ─────────────────────────────────────────────

  /// Direct business creation endpoint: POST /api/business
  /// Required: businessName, ownerEmail, country
  /// Optional: email, phone, website
  /// Do NOT send: business_reference, id, created_at, updated_at
  Future<Map<String, dynamic>> createBusiness({
    required String businessName,
    required String ownerEmail,
    required String country,
    String? email,
    String? phone,
    String? website,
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

  /// Onboarding step 4 – save business draft to user_onboarding table.
  /// Field names match OnboardingController.saveBusiness validation exactly.
  /// Required: name
  /// Optional: category, registration_number, tax_number, email, phone, address, description
  /// NOT sent: owner_email, country, website (not validated by this endpoint)
  Future<Map<String, dynamic>> saveBusinessDetails({
    required String businessName,
    required String country,
    required String ownerEmail,
    String? email,
    String? phone,
    String? website,
  }) async {
    return createBusiness(
      businessName: businessName,
      ownerEmail: ownerEmail,
      country: country,
      email: email,
      phone: phone,
      website: website,
    );
  }

  Future<Map<String, dynamic>> saveLegacyBusinessDraft({
    required String name,
    String? category,
    String? registrationNumber,
    String? taxNumber,
    String? email,
    String? phone,
    String? address,
    String? description,
  }) async {
    final token = await getToken();
    if (token == null) throw Exception('Not authenticated');

    final Map<String, dynamic> body = {'name': name};
    if (category != null && category.isNotEmpty) body['category'] = category;
    if (registrationNumber != null && registrationNumber.isNotEmpty) body['registration_number'] = registrationNumber;
    if (taxNumber != null && taxNumber.isNotEmpty) body['tax_number'] = taxNumber;
    if (email != null && email.isNotEmpty) body['email'] = email;
    if (phone != null && phone.isNotEmpty) body['phone'] = phone;
    if (address != null && address.isNotEmpty) body['address'] = address;
    if (description != null && description.isNotEmpty) body['description'] = description;

    final response = await http.post(
      Uri.parse(ApiConstants.onboardingBusiness),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode(body),
    );
    return _handleResponse(response);
  }

  // ── Step 5 – Branch details ───────────────────────────────────────────────

  Future<Map<String, dynamic>> createBranch({
    required String branchId,
    required String businessReference,
    required String branchName,
    required String branchCode,
    required String ownerEmail,
    required String branchType,
    required int numberOfEmployees,
    String? address,
    String? city,
    String? suburb,
    String? province,
    String? country,
    String? phoneNumber,
    String? emailAddress,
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

  /// Onboarding step 5 – save branches draft to user_onboarding table.
  /// Each branch: name (required), phone, email, address, city, country (all nullable).
  /// NOT sent: branch_id, branch_code, branch_type, number_of_employees (not validated by this endpoint).
  Future<Map<String, dynamic>> saveBranches({
    required List<Map<String, dynamic>> branches,
  }) async {
    final token = await getToken();
    if (token == null) throw Exception('Not authenticated');
    final response = await http.post(
      Uri.parse(ApiConstants.onboardingBranches),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode({'branches': branches}),
    );
    return _handleResponse(response);
  }

  // ── Step 6 – Confirm onboarding ───────────────────────────────────────────

  Future<Map<String, dynamic>> confirmOnboarding() async {
    final token = await getToken();
    if (token == null) throw Exception('Not authenticated');
    final response = await http.post(
      Uri.parse(ApiConstants.onboardingConfirm),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
    );
    return _handleResponse(response);
  }

  Future<Map<String, dynamic>> finalizeOnboarding({
    required String email,
    required Map<String, dynamic> personalData,
    required Map<String, dynamic> businessData,
    required List<Map<String, dynamic>> branchesData,
  }) async {
    try {
      if (branchesData.isEmpty) {
        return {
          'success': false,
          'message':
              'At least one branch is required before finishing onboarding.',
        };
      }

      final ownerResult = await createOwner(
        firstName: _pickString(personalData, ['first_name', 'firstName']),
        lastName: _pickString(personalData, ['last_name', 'lastName']),
        email: email,
        phone1: _pickString(personalData, ['phone1', 'phone']),
        phone2: _pickOptionalString(personalData, ['phone2']),
      );
      if (ownerResult['success'] != true) {
        return ownerResult;
      }

      final primaryBranch = branchesData.first;
      final businessCountry =
          _pickOptionalString(businessData, ['country']) ??
          _pickOptionalString(primaryBranch, ['country']);
      if (businessCountry == null || businessCountry.isEmpty) {
        return {
          'success': false,
          'message': 'Business country is required to finish onboarding.',
        };
      }

      final businessResult = await createBusiness(
        businessName: _pickString(businessData, ['business_name', 'name']),
        ownerEmail: _pickOptionalString(businessData, ['owner_email']) ?? email,
        country: businessCountry,
        email: _pickOptionalString(businessData, ['email']),
        phone: _pickOptionalString(businessData, ['phone']),
        website: _pickOptionalString(businessData, ['website']),
      );
      if (businessResult['success'] != true) {
        return businessResult;
      }

      final businessReference = _extractBusinessReference(businessResult['data']);
      if (businessReference == null || businessReference.isEmpty) {
        return {
          'success': false,
          'message':
              'Business was created but no business reference was returned.',
        };
      }

      for (final branch in branchesData) {
        final employees = _pickInt(
          branch,
          ['number_of_employees', 'numberOfEmployees'],
        );
        if (employees == null) {
          return {
            'success': false,
            'message':
                'Number of employees is required for each branch before finishing onboarding.',
          };
        }

        final branchResult = await createBranch(
          branchId: _pickString(branch, ['branch_id', 'branchId']),
          businessReference: businessReference,
          branchName: _pickString(
            branch,
            ['branch_name', 'name', 'branchName'],
          ),
          branchCode: _pickString(branch, ['branch_code', 'branchCode']),
          ownerEmail: _pickOptionalString(branch, ['owner_email']) ?? email,
          branchType: _pickString(branch, ['branch_type', 'branchType']),
          numberOfEmployees: employees,
          address: _pickOptionalString(branch, ['address']),
          city: _pickOptionalString(branch, ['city']),
          suburb: _pickOptionalString(branch, ['suburb']),
          province: _pickOptionalString(branch, ['province']),
          country: _pickOptionalString(branch, ['country']),
          phoneNumber:
              _pickOptionalString(branch, ['phone_number', 'phoneNumber']) ??
              _pickOptionalString(branch, ['phone']),
          emailAddress:
              _pickOptionalString(branch, ['email_address', 'emailAddress']) ??
              _pickOptionalString(branch, ['email']),
        );
        if (branchResult['success'] != true) {
          return branchResult;
        }
      }

      return {
        'success': true,
        'message': 'Your onboarding data was saved successfully.',
      };
    } on ArgumentError catch (e) {
      return {
        'success': false,
        'message': e.message?.toString() ?? 'Missing required onboarding data.',
      };
    }
  }

  // ── Onboarding status ─────────────────────────────────────────────────────

  Future<Map<String, dynamic>> getOnboardingStatus() async {
    final token = await getToken();
    if (token == null) throw Exception('Not authenticated');
    final response = await http.get(
      Uri.parse(ApiConstants.onboardingStatus),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
    );
    return _handleResponse(response);
  }

  // ── Response handler ──────────────────────────────────────────────────────

  Map<String, dynamic> _handleResponse(http.Response response) {
    final rawBody = response.body.trim();

    try {
      final Map<String, dynamic> json = jsonDecode(response.body);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        return {
          ...json,
          'success': json['success'] ?? true,
          'message': _extractMessage(json) ?? 'Request completed successfully.',
          'needs_verification': _needsVerification(json),
          'email_taken': _hasEmailTakenError(json),
          'password_error': _hasPasswordError(json),
          'statusCode': response.statusCode,
        };
      }

      final message =
          _extractErrorMessage(json) ??
          _extractMessage(json) ??
          'Request failed with status ${response.statusCode}.';

      return {
        'success': false,
        'message': message,
        'errors': json['errors'] ?? {},
        'needs_verification': _needsVerification(json, fallbackMessage: message),
        'email_taken': _hasEmailTakenError(json),
        'password_error': _hasPasswordError(json, fallbackMessage: message),
        'statusCode': response.statusCode,
        'rawBody': rawBody,
      };
    } catch (e) {
      return {
        'success': false,
        'message': rawBody.isNotEmpty
            ? rawBody
            : 'Network error or invalid response',
        'errors': {},
        'needs_verification': _needsVerification(
          const {},
          fallbackMessage: rawBody,
        ),
        'email_taken': _looksLikeEmailTaken(rawBody),
        'password_error': _looksLikePasswordError(rawBody),
        'statusCode': response.statusCode,
        'rawBody': rawBody,
      };
    }
  }

  String? _extractMessage(Map<String, dynamic> json) {
    final directMessage = json['message']?.toString().trim();
    if (directMessage != null && directMessage.isNotEmpty) {
      return directMessage;
    }

    final error = json['error']?.toString().trim();
    if (error != null && error.isNotEmpty) {
      return error;
    }

    final errors = json['errors'];
    if (errors is Map<String, dynamic> && errors.isNotEmpty) {
      for (final value in errors.values) {
        if (value is List && value.isNotEmpty) {
          final first = value.first.toString().trim();
          if (first.isNotEmpty) return first;
        }
        final text = value?.toString().trim();
        if (text != null && text.isNotEmpty) return text;
      }
    }

    return null;
  }

  String? _extractErrorMessage(Map<String, dynamic> json) {
    final validationMessage = json['message']?.toString().trim().toLowerCase();
    final shouldPreferFieldErrors = validationMessage == 'validation failed' ||
        validationMessage == 'the given data was invalid.' ||
        validationMessage == 'the given data was invalid';

    if (!shouldPreferFieldErrors) {
      return null;
    }

    final errors = json['errors'];
    if (errors is! Map<String, dynamic>) {
      return null;
    }

    for (final value in errors.values) {
      if (value is List && value.isNotEmpty) {
        final first = value.first.toString().trim();
        if (first.isNotEmpty) return first;
      }
      final text = value?.toString().trim();
      if (text != null && text.isNotEmpty) return text;
    }

    return null;
  }

  bool _needsVerification(
    Map<String, dynamic> json, {
    String? fallbackMessage,
  }) {
    final directValue = json['needs_verification'];
    if (directValue is bool) return directValue;

    final candidates = [
      json['message']?.toString(),
      json['error']?.toString(),
      fallbackMessage,
    ];

    for (final candidate in candidates) {
      final text = candidate?.trim().toLowerCase();
      if (text == null || text.isEmpty) continue;
      if ((text.contains('verify') || text.contains('verification')) &&
          text.contains('email')) {
        return true;
      }
      if (text.contains('otp')) {
        return true;
      }
    }

    return false;
  }

  bool _hasEmailTakenError(Map<String, dynamic> json) {
    final errors = json['errors'];
    if (errors is Map<String, dynamic>) {
      final emailErrors = errors['email'];
      if (emailErrors is List) {
        for (final item in emailErrors) {
          if (_looksLikeEmailTaken(item?.toString())) {
            return true;
          }
        }
      }
    }

    return _looksLikeEmailTaken(json['message']?.toString()) ||
        _looksLikeEmailTaken(json['error']?.toString());
  }

  bool _hasPasswordError(
    Map<String, dynamic> json, {
    String? fallbackMessage,
  }) {
    final errors = json['errors'];
    if (errors is Map<String, dynamic>) {
      for (final key in ['password', 'email']) {
        final fieldErrors = errors[key];
        if (fieldErrors is List) {
          for (final item in fieldErrors) {
            if (_looksLikePasswordError(item?.toString())) {
              return true;
            }
          }
        } else if (_looksLikePasswordError(fieldErrors?.toString())) {
          return true;
        }
      }
    }

    return _looksLikePasswordError(json['message']?.toString()) ||
        _looksLikePasswordError(json['error']?.toString()) ||
        _looksLikePasswordError(fallbackMessage);
  }

  bool _looksLikeEmailTaken(String? message) {
    final text = message?.trim().toLowerCase();
    if (text == null || text.isEmpty) return false;
    return text.contains('already been taken') ||
        text.contains('email has already') ||
        text.contains('email already') ||
        text.contains('already exists') ||
        text.contains('account already exists');
  }

  bool _looksLikePasswordError(String? message) {
    final text = message?.trim().toLowerCase();
    if (text == null || text.isEmpty) return false;
    return text.contains('incorrect password') ||
        text.contains('wrong password') ||
        text.contains('invalid password') ||
        text.contains('password is incorrect') ||
        text.contains('invalid credentials') ||
        text.contains('credentials do not match');
  }

  String _pickString(Map<String, dynamic> data, List<String> keys) {
    final value = _pickOptionalString(data, keys);
    if (value == null || value.isEmpty) {
      throw ArgumentError('Missing required value for ${keys.join('/')}');
    }
    return value;
  }

  String? _pickOptionalString(Map<String, dynamic> data, List<String> keys) {
    for (final key in keys) {
      final value = data[key];
      if (value == null) continue;
      final text = value.toString().trim();
      if (text.isNotEmpty) return text;
    }
    return null;
  }

  int? _pickInt(Map<String, dynamic> data, List<String> keys) {
    for (final key in keys) {
      final value = data[key];
      if (value == null) continue;
      if (value is int) return value;
      final parsed = int.tryParse(value.toString().trim());
      if (parsed != null) return parsed;
    }
    return null;
  }

  String? _extractBusinessReference(dynamic data) {
    if (data is! Map<String, dynamic>) return null;

    final direct = _pickOptionalString(data, [
      'business_reference',
      'reference',
      'businessReference',
    ]);
    if (direct != null) return direct;

    final nestedBusiness = data['business'];
    if (nestedBusiness is Map<String, dynamic>) {
      return _pickOptionalString(nestedBusiness, [
        'business_reference',
        'reference',
        'businessReference',
      ]);
    }

    return null;
  }
}
