import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import '../constants/api_constants.dart';
import '../utils/website_utils.dart';
import 'auth_storage.dart';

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
    await AuthStorage.clearAuthSession();
  }

  // ── Auth ─────────────────────────────────────────────────────────────────

  Future<Map<String, dynamic>> register({
    required String email,
    required String password,
    required String passwordConfirmation,
  }) async {
    return _performRequest(() {
      return http.post(
        Uri.parse(ApiConstants.register),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'email': email,
          'password': password,
          'password_confirmation': passwordConfirmation,
        }),
      );
    });
  }

  Future<Map<String, dynamic>> checkCredentials({required String email}) async {
    return _performRequest(() {
      return http.post(
        Uri.parse(ApiConstants.checkCredentials),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'email': email}),
      );
    });
  }

  Future<Map<String, dynamic>> updatePassword({
    required String email,
    required String password,
    required String passwordConfirmation,
  }) async {
    return _performRequest(() {
      return http.post(
        Uri.parse(ApiConstants.updatePassword),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'email': email,
          'password': password,
          'password_confirmation': passwordConfirmation,
        }),
      );
    });
  }

  Future<Map<String, dynamic>> verifyOtp({
    required String email,
    required String otp,
  }) async {
    final result = await _performRequest(() {
      return http.post(
        Uri.parse(ApiConstants.verifyOtp),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'email': email, 'otp': otp}),
      );
    });
    if (result['success'] == true && result['data']?['token'] != null) {
      await AuthStorage.clearAuthSession();
      await saveToken(result['data']['token']);
    }
    return result;
  }

  Future<Map<String, dynamic>> resendOtp({required String email}) async {
    return _performRequest(() {
      return http.post(
        Uri.parse(ApiConstants.resendOtp),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'email': email}),
      );
    });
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

        final cities =
            data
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
    final result = await _performRequest(() {
      return http.post(
        Uri.parse(ApiConstants.login),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'email': email, 'password': password}),
      );
    });
    if (result['success'] == true) {
      await _saveAuthSessionFromResult(result);
    }
    return result;
  }

  bool isRegistrationComplete(Map<String, dynamic> result) {
    return _extractStatusFlag(
          result,
          dataKeys: const ['registration_status', 'registered'],
          userKeys: const ['registered'],
        ) ??
        false;
  }

  bool isAccountActive(Map<String, dynamic> result) {
    return _extractStatusFlag(
          result,
          dataKeys: const ['active_status', 'active'],
          userKeys: const ['active'],
        ) ??
        true;
  }

  bool isRegistrationIncompleteResult(Map<String, dynamic> result) {
    final registrationComplete = _extractStatusFlag(
      result,
      dataKeys: const ['registration_status', 'registered'],
      userKeys: const ['registered'],
    );
    if (registrationComplete == true) return false;
    final message = _resultMessage(result);
    return result['statusCode'] == 403 &&
        !(_boolResult(result['needs_verification']) ?? false) &&
        !isInactiveAccountResult(result) &&
        (registrationComplete == false ||
            message.contains('registration') ||
            message.contains('registered') ||
            message.contains('incomplete') ||
            message.contains('not completed') ||
            message.contains('onboarding'));
  }

  bool isInactiveAccountResult(Map<String, dynamic> result) {
    if (!isAccountActive(result)) return true;
    final message = _resultMessage(result);
    return result['statusCode'] == 403 &&
        (message.contains('inactive') ||
            message.contains('not active') ||
            message.contains('blocked') ||
            message.contains('disabled'));
  }

  bool isInvalidCredentialsResult(Map<String, dynamic> result) {
    if (result['statusCode'] == 401) return true;
    final message = _resultMessage(result);
    return message.contains('invalid email or password') ||
        message.contains('invalid credentials') ||
        message.contains('incorrect password');
  }

  Future<Map<String, dynamic>> getCurrentUser() async {
    final token = await getToken();
    if (token == null) throw Exception('Not authenticated');
    final result = await _performRequest(() {
      return http.get(
        Uri.parse(ApiConstants.me),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );
    });
    if (result['success'] == true) {
      await _saveAuthSessionFromResult(result);
    }
    return result;
  }

  Future<Map<String, dynamic>> logout() async {
    final token = await getToken();
    if (token == null) {
      await deleteToken();
      return {'success': true, 'message': 'Already logged out'};
    }
    final result = await _performRequest(() {
      return http.post(
        Uri.parse(ApiConstants.logout),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );
    });
    await deleteToken();
    return result;
  }

  // ── Step 3 – Personal details ─────────────────────────────────────────────

  /// Used by both the standalone user-detail flow and onboarding step 3.
  Future<Map<String, dynamic>> createOwner({
    required String firstName,
    required String lastName,
    required String email,
    required String phone1,
    String? phone2,
  }) async {
    final token = await getToken();
    if (token == null) throw Exception('Not authenticated');
    return _performRequest(() {
      return http.post(
        Uri.parse(ApiConstants.userDetails),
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
    });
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
    return _performRequest(() {
      return http.post(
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
    });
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

    return _performRequest(() {
      return http.post(
        Uri.parse(ApiConstants.business),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode(body),
      );
    });
  }

  /// Onboarding step 4 – save business draft to user_onboarding.business_data.
  /// We send both `name` and `business_name` to satisfy current backend draft
  /// validation while preserving the business schema needed later on confirm.
  Future<Map<String, dynamic>> saveBusinessDetails({
    required String businessName,
    required String country,
    required String ownerEmail,
    String? email,
    String? phone,
    String? website,
  }) async {
    final token = await getToken();
    if (token == null) throw Exception('Not authenticated');

    final Map<String, dynamic> body = {
      'name': businessName,
      'business_name': businessName,
      'owner_email': ownerEmail,
      'country': country,
    };
    if (email != null && email.isNotEmpty) body['email'] = email;
    if (phone != null && phone.isNotEmpty) body['phone'] = phone;
    if (website != null && website.isNotEmpty) body['website'] = website;

    return _performRequest(() {
      return http.post(
        Uri.parse(ApiConstants.onboardingBusiness),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode(body),
      );
    });
  }

  // ── Step 5 – Branch details ───────────────────────────────────────────────

  Future<Map<String, dynamic>> createBranch({
    required String businessReference,
    required String branchName,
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
      'business_reference': businessReference,
      'branch_name': branchName,
      'owner_email': ownerEmail,
      'branch_type': branchType,
      'number_of_employees': numberOfEmployees,
    };
    if (address != null && address.isNotEmpty) body['address'] = address;
    if (city != null && city.isNotEmpty) body['city'] = city;
    if (suburb != null && suburb.isNotEmpty) body['suburb'] = suburb;
    if (province != null && province.isNotEmpty) body['province'] = province;
    if (country != null && country.isNotEmpty) body['country'] = country;
    if (phoneNumber != null && phoneNumber.isNotEmpty) {
      body['phone_number'] = phoneNumber;
    }
    if (emailAddress != null && emailAddress.isNotEmpty) {
      body['email_address'] = emailAddress;
    }

    return _performRequest(() {
      return http.post(
        Uri.parse(ApiConstants.branches),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode(body),
      );
    });
  }

  /// Onboarding step 5 – save branches draft to user_onboarding.branches_data.
  /// Draft payload may include both simple onboarding keys (`name`, `phone`,
  /// `email`) and final branch keys (`branch_name`, `phone_number`,
  /// `email_address`, `branch_type`, `number_of_employees`) so resume and
  /// confirm can both work from backend data.
  Future<Map<String, dynamic>> saveBranches({
    required List<Map<String, dynamic>> branches,
  }) async {
    final token = await getToken();
    if (token == null) throw Exception('Not authenticated');
    return _performRequest(() {
      return http.post(
        Uri.parse(ApiConstants.onboardingBranches),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({'branches': branches}),
      );
    });
  }

  // ── Step 6 – Confirm onboarding ───────────────────────────────────────────

  Future<Map<String, dynamic>> confirmOnboarding() async {
    final token = await getToken();
    if (token == null) throw Exception('Not authenticated');
    final result = await _performRequest(() {
      return http.post(
        Uri.parse(ApiConstants.onboardingConfirm),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );
    });
    if (result['success'] == true) {
      await _saveAuthSessionFromResult(result);
    }
    return result;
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
        website: _normalizeOptionalWebsite(
          _pickOptionalString(businessData, ['website']),
        ),
      );
      if (businessResult['success'] != true) {
        return businessResult;
      }

      final businessReference = _extractBusinessReference(
        businessResult['data'],
      );
      if (businessReference == null || businessReference.isEmpty) {
        return {
          'success': false,
          'message':
              'Business was created but no business reference was returned.',
        };
      }

      for (final branch in branchesData) {
        final employees = _pickInt(branch, [
          'number_of_employees',
          'numberOfEmployees',
        ]);
        if (employees == null) {
          return {
            'success': false,
            'message':
                'Number of employees is required for each branch before finishing onboarding.',
          };
        }

        final branchResult = await createBranch(
          businessReference: businessReference,
          branchName: _pickString(branch, [
            'branch_name',
            'name',
            'branchName',
          ]),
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
    return _performRequest(() {
      return http.get(
        Uri.parse(ApiConstants.onboardingStatus),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );
    });
  }

  // ── Response handler ──────────────────────────────────────────────────────

  Future<void> _saveAuthSessionFromResult(Map<String, dynamic> result) async {
    final data = _normalizeMap(result['data']);
    if (data == null) return;

    final token = _pickOptionalString(data, ['token']);
    if (token != null) {
      await saveToken(token);
    }

    final user = _normalizeMap(data['user']);
    final branchSession = _normalizeMap(data['branch_session']);
    final branches =
        _normalizeMapList(user?['branches']) ??
        _normalizeMapList(branchSession?['branches']) ??
        _normalizeMapList(data['branches']);
    final branch =
        _normalizeMap(user?['branch']) ??
        _normalizeMap(data['branch']) ??
        (branches != null && branches.isNotEmpty ? branches.first : null);

    final role =
        _pickOptionalString(user ?? const <String, dynamic>{}, ['role']) ??
        _pickOptionalString(data, ['role']);
    final branchReference =
        _pickOptionalString(data, ['branch_reference']) ??
        _pickOptionalString(branchSession ?? const <String, dynamic>{}, [
          'branch_reference',
        ]) ??
        _pickOptionalString(user ?? const <String, dynamic>{}, [
          'branch_reference',
        ]) ??
        _pickOptionalString(branch ?? const <String, dynamic>{}, [
          'branch_reference',
        ]);
    final branchId =
        _pickInt(data, ['branch_id']) ??
        _pickInt(branchSession ?? const <String, dynamic>{}, ['branch_id']) ??
        _pickInt(user ?? const <String, dynamic>{}, ['branch_id']) ??
        _pickInt(branch ?? const <String, dynamic>{}, ['branch_id', 'id']);

    if (user == null &&
        role == null &&
        branchReference == null &&
        branchId == null &&
        branch == null &&
        branches == null) {
      return;
    }

    await AuthStorage.saveAuthSession(
      user: user,
      role: role,
      branchReference: branchReference,
      branchId: branchId,
      branch: branch,
      branches: branches,
    );
  }

  Map<String, dynamic>? _normalizeMap(dynamic value) {
    if (value is Map<String, dynamic>) {
      return value;
    }
    if (value is Map) {
      return value.map((key, item) => MapEntry(key.toString(), item));
    }
    return null;
  }

  List<Map<String, dynamic>>? _normalizeMapList(dynamic value) {
    if (value is! List) return null;
    return value
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  Future<Map<String, dynamic>> _performRequest(
    Future<http.Response> Function() request,
  ) async {
    try {
      final response = await request();
      return _handleResponse(response);
    } catch (error, stackTrace) {
      debugPrint('[AuthService] Request exception: $error');
      debugPrintStack(
        label: '[AuthService] Request exception stack trace',
        stackTrace: stackTrace,
      );
      return {
        'success': false,
        'message': 'Request failed. Please try again.',
        'errors': const {},
        'needs_verification': false,
        'email_taken': false,
        'password_error': false,
        'statusCode': 0,
        'rawBody': '',
      };
    }
  }

  Map<String, dynamic> _handleResponse(http.Response response) {
    final rawBody = response.body.trim();

    try {
      final Map<String, dynamic> json = jsonDecode(response.body);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        return {
          ...json,
          'data': json['data'],
          'success': json['success'] ?? true,
          'message': _extractMessage(json) ?? 'Request completed successfully.',
          'needs_verification': _needsVerification(json),
          'email_taken': _hasEmailTakenError(json),
          'password_error': _hasPasswordError(json),
          'retry_after_seconds': _extractRetryAfterSeconds(
            json,
            fallbackMessage: rawBody,
            response: response,
          ),
          'statusCode': response.statusCode,
        };
      }

      final message =
          (response.statusCode >= 500
              ? 'Server error. Please try again in a moment.'
              : null) ??
          _extractErrorMessage(json) ??
          _extractMessage(json) ??
          'Request failed with status ${response.statusCode}.';

      _logFailedResponse(
        response: response,
        rawBody: rawBody,
        resolvedMessage: message,
      );

      return {
        'success': false,
        'data': json['data'],
        'message': message,
        'errors': json['errors'] ?? {},
        'needs_verification': _needsVerification(
          json,
          fallbackMessage: message,
        ),
        'email_taken': _hasEmailTakenError(json),
        'password_error': _hasPasswordError(json, fallbackMessage: message),
        'retry_after_seconds': _extractRetryAfterSeconds(
          json,
          fallbackMessage: message,
          response: response,
        ),
        'statusCode': response.statusCode,
        'rawBody': rawBody,
      };
    } catch (error, stackTrace) {
      final message = _formatUnexpectedResponseMessage(response, rawBody);
      _logFailedResponse(
        response: response,
        rawBody: rawBody,
        resolvedMessage: message,
        parseError: error,
        stackTrace: stackTrace,
      );
      return {
        'success': false,
        'data': null,
        'message': message,
        'errors': {},
        'needs_verification': _needsVerification(
          const {},
          fallbackMessage: rawBody,
        ),
        'email_taken': _looksLikeEmailTaken(rawBody),
        'password_error': _looksLikePasswordError(rawBody),
        'retry_after_seconds': _extractRetryAfterSeconds(
          const {},
          fallbackMessage: rawBody,
          response: response,
        ),
        'statusCode': response.statusCode,
        'rawBody': rawBody,
      };
    }
  }

  String _formatUnexpectedResponseMessage(
    http.Response response,
    String rawBody,
  ) {
    if (_looksLikeHtmlResponse(rawBody)) {
      return 'The server returned an HTML page instead of a login response. Check the API/server and see the debug logs for details.';
    }

    if (rawBody.isNotEmpty) {
      return rawBody;
    }

    return 'Network error or invalid response';
  }

  bool _looksLikeHtmlResponse(String value) {
    final normalized = value.trimLeft().toLowerCase();
    return normalized.startsWith('<!doctype html') ||
        normalized.startsWith('<html') ||
        normalized.contains('<body') ||
        normalized.contains('</html>');
  }

  void _logFailedResponse({
    required http.Response response,
    required String rawBody,
    required String resolvedMessage,
    Object? parseError,
    StackTrace? stackTrace,
  }) {
    debugPrint('[AuthService] Request failed');
    debugPrint('[AuthService] URL: ${response.request?.url}');
    debugPrint('[AuthService] Status: ${response.statusCode}');
    debugPrint(
      '[AuthService] Content-Type: ${response.headers['content-type'] ?? 'unknown'}',
    );
    if (parseError != null) {
      debugPrint('[AuthService] Parse error: $parseError');
      if (stackTrace != null) {
        debugPrintStack(
          label: '[AuthService] Response parse stack trace',
          stackTrace: stackTrace,
        );
      }
    }
    debugPrint('[AuthService] Resolved message: $resolvedMessage');
    debugPrint('[AuthService] Body preview: ${_truncateForLog(rawBody)}');
  }

  String _truncateForLog(String value, {int maxLength = 1600}) {
    if (value.length <= maxLength) return value;
    return '${value.substring(0, maxLength)}...';
  }

  bool? _extractStatusFlag(
    Map<String, dynamic> result, {
    required List<String> dataKeys,
    required List<String> userKeys,
  }) {
    for (final key in dataKeys) {
      final value = _boolResult(
        result['data'] is Map<String, dynamic>
            ? (result['data'] as Map<String, dynamic>)[key]
            : null,
      );
      if (value != null) return value;
    }

    final data = result['data'];
    if (data is Map<String, dynamic>) {
      final user = data['user'];
      if (user is Map<String, dynamic>) {
        for (final key in userKeys) {
          final value = _boolResult(user[key]);
          if (value != null) return value;
        }
      }
    }

    return null;
  }

  bool? _boolResult(dynamic value) {
    if (value is bool) return value;
    if (value is num) return value != 0;
    if (value is String) {
      final normalized = value.trim().toLowerCase();
      if (normalized == 'true' || normalized == '1') return true;
      if (normalized == 'false' || normalized == '0') return false;
    }
    return null;
  }

  String _resultMessage(Map<String, dynamic> result) {
    return (result['message']?.toString() ?? '').trim().toLowerCase();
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
    final shouldPreferFieldErrors =
        validationMessage == 'validation failed' ||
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

  bool _hasPasswordError(Map<String, dynamic> json, {String? fallbackMessage}) {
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

  int? _extractRetryAfterSeconds(
    Map<String, dynamic> json, {
    String? fallbackMessage,
    http.Response? response,
  }) {
    final directCandidates = [
      json['retry_after'],
      json['retryAfter'],
      json['retry_after_seconds'],
      json['retryAfterSeconds'],
      json['seconds_remaining'],
      json['secondsRemaining'],
      json['wait_seconds'],
      json['waitSeconds'],
    ];

    final data = json['data'];
    if (data is Map<String, dynamic>) {
      directCandidates.addAll([
        data['retry_after'],
        data['retryAfter'],
        data['retry_after_seconds'],
        data['retryAfterSeconds'],
        data['seconds_remaining'],
        data['secondsRemaining'],
        data['wait_seconds'],
        data['waitSeconds'],
      ]);
    }

    for (final candidate in directCandidates) {
      final parsed = _parseRetryAfterValue(candidate);
      if (parsed != null && parsed > 0) return parsed;
    }

    final headerValue = response?.headers['retry-after'];
    final headerSeconds = _parseRetryAfterValue(headerValue);
    if (headerSeconds != null && headerSeconds > 0) {
      return headerSeconds;
    }

    return _extractRetryAfterFromText(
      _extractMessage(json) ?? json['error']?.toString() ?? fallbackMessage,
    );
  }

  int? _parseRetryAfterValue(dynamic value) {
    if (value is int) return value;
    if (value is double) return value.ceil();
    if (value is String) {
      return int.tryParse(value.trim());
    }
    return null;
  }

  int? _extractRetryAfterFromText(String? message) {
    final text = message?.trim().toLowerCase();
    if (text == null || text.isEmpty) return null;
    if (!(text.contains('wait') ||
        text.contains('retry') ||
        text.contains('resend') ||
        text.contains('otp'))) {
      return null;
    }

    final minuteMatch = RegExp(
      r'(\d+)\s*(minute|minutes|min)\b',
    ).firstMatch(text);
    if (minuteMatch != null) {
      final minutes = int.tryParse(minuteMatch.group(1) ?? '');
      if (minutes != null && minutes > 0) return minutes * 60;
    }

    final secondMatch = RegExp(
      r'(\d+)\s*(second|seconds|sec|secs|s)\b',
    ).firstMatch(text);
    if (secondMatch != null) {
      final seconds = int.tryParse(secondMatch.group(1) ?? '');
      if (seconds != null && seconds > 0) return seconds;
    }

    return null;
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

  String? _normalizeOptionalWebsite(String? website) {
    final text = website?.trim();
    if (text == null || text.isEmpty) return null;
    final normalized = normalizeWebsiteValue(text);
    if (!isValidWebsiteValue(normalized)) {
      throw ArgumentError('Enter a valid website.');
    }
    return canonicalizeWebsiteValue(normalized);
  }
}
