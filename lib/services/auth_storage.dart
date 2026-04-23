import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'dart:convert';

class AuthStorage {
  static const FlutterSecureStorage _storage = FlutterSecureStorage();
  static const String _tokenKey = 'auth_token';
  static const String _userKey = 'auth_user';
  static const String _roleKey = 'auth_role';
  static const String _branchReferenceKey = 'auth_branch_reference';
  static const String _branchIdKey = 'auth_branch_id';
  static const String _branchKey = 'auth_branch';
  static const String _branchesKey = 'auth_branches';
  static const String _businessDraftPrefix = 'business_draft_';
  static const String _branchesDraftPrefix = 'branches_draft_';

  static Future<void> saveToken(String token) async {
    await _storage.write(key: _tokenKey, value: token);
  }

  static Future<String?> getToken() async {
    return _storage.read(key: _tokenKey);
  }

  static Future<void> clearToken() async {
    await _storage.delete(key: _tokenKey);
  }

  static Future<void> saveAuthSession({
    Map<String, dynamic>? user,
    String? role,
    String? branchReference,
    int? branchId,
    Map<String, dynamic>? branch,
    List<Map<String, dynamic>>? branches,
  }) async {
    if (user != null) {
      await _storage.write(key: _userKey, value: jsonEncode(user));
    }

    final normalizedRole = role?.trim();
    if (normalizedRole != null && normalizedRole.isNotEmpty) {
      await _storage.write(key: _roleKey, value: normalizedRole);
    }

    final normalizedBranchReference = branchReference?.trim();
    if (normalizedBranchReference != null &&
        normalizedBranchReference.isNotEmpty) {
      await _storage.write(
        key: _branchReferenceKey,
        value: normalizedBranchReference,
      );
    }

    if (branchId != null) {
      await _storage.write(key: _branchIdKey, value: branchId.toString());
    }

    if (branch != null) {
      await _storage.write(key: _branchKey, value: jsonEncode(branch));
    }

    if (branches != null) {
      await _storage.write(key: _branchesKey, value: jsonEncode(branches));
    }
  }

  static Future<void> saveActiveBranch({
    required String branchReference,
    int? branchId,
    Map<String, dynamic>? branch,
  }) async {
    final normalizedBranchReference = branchReference.trim();
    if (normalizedBranchReference.isEmpty) return;

    await _storage.write(
      key: _branchReferenceKey,
      value: normalizedBranchReference,
    );
    if (branchId != null) {
      await _storage.write(key: _branchIdKey, value: branchId.toString());
    }
    if (branch != null) {
      await _storage.write(key: _branchKey, value: jsonEncode(branch));
    }
  }

  static Future<Map<String, dynamic>?> getUser() async {
    return _readJsonMap(_userKey);
  }

  static Future<String?> getRole() async {
    final role = await _storage.read(key: _roleKey);
    final normalized = role?.trim();
    return normalized == null || normalized.isEmpty ? null : normalized;
  }

  static Future<String?> getActiveBranchReference() async {
    final branchReference = await _storage.read(key: _branchReferenceKey);
    final normalized = branchReference?.trim();
    return normalized == null || normalized.isEmpty ? null : normalized;
  }

  static Future<int?> getActiveBranchId() async {
    final raw = await _storage.read(key: _branchIdKey);
    if (raw == null || raw.trim().isEmpty) return null;
    return int.tryParse(raw.trim());
  }

  static Future<Map<String, dynamic>?> getActiveBranch() async {
    return _readJsonMap(_branchKey);
  }

  static Future<List<Map<String, dynamic>>> getBranches() async {
    final raw = await _storage.read(key: _branchesKey);
    if (raw == null || raw.isEmpty) return const <Map<String, dynamic>>[];

    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return decoded
            .whereType<Map>()
            .map((item) => Map<String, dynamic>.from(item))
            .toList();
      }
    } catch (_) {}

    return const <Map<String, dynamic>>[];
  }

  static Future<void> clearAuthSession() async {
    await _storage.delete(key: _tokenKey);
    await _storage.delete(key: _userKey);
    await _storage.delete(key: _roleKey);
    await _storage.delete(key: _branchReferenceKey);
    await _storage.delete(key: _branchIdKey);
    await _storage.delete(key: _branchKey);
    await _storage.delete(key: _branchesKey);
  }

  static Future<void> saveBusinessDraft(
    String email,
    Map<String, dynamic> draft,
  ) async {
    await _storage.write(
      key: '$_businessDraftPrefix${_normalizeEmail(email)}',
      value: jsonEncode(draft),
    );
  }

  static Future<Map<String, dynamic>?> getBusinessDraft(String email) async {
    final raw = await _storage.read(
      key: '$_businessDraftPrefix${_normalizeEmail(email)}',
    );
    if (raw == null || raw.isEmpty) return null;

    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return decoded;
      }
    } catch (_) {}

    return null;
  }

  static Future<void> saveBranchesDraft(
    String email,
    List<Map<String, dynamic>> drafts,
  ) async {
    await _storage.write(
      key: '$_branchesDraftPrefix${_normalizeEmail(email)}',
      value: jsonEncode(drafts),
    );
  }

  static Future<List<Map<String, dynamic>>?> getBranchesDraft(
    String email,
  ) async {
    final raw = await _storage.read(
      key: '$_branchesDraftPrefix${_normalizeEmail(email)}',
    );
    if (raw == null || raw.isEmpty) return null;

    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return decoded
            .whereType<Map>()
            .map((item) => Map<String, dynamic>.from(item))
            .toList();
      }
    } catch (_) {}

    return null;
  }

  static Future<Map<String, dynamic>> mergeOnboardingDrafts({
    required String email,
    Map<String, dynamic>? onboardingData,
  }) async {
    return onboardingData == null
        ? <String, dynamic>{}
        : Map<String, dynamic>.from(onboardingData);
  }

  static Future<void> clearOnboardingDrafts(String email) async {
    final normalizedEmail = _normalizeEmail(email);
    await _storage.delete(key: '$_businessDraftPrefix$normalizedEmail');
    await _storage.delete(key: '$_branchesDraftPrefix$normalizedEmail');
  }

  static Future<Map<String, dynamic>?> _readJsonMap(String key) async {
    final raw = await _storage.read(key: key);
    if (raw == null || raw.isEmpty) return null;

    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return decoded;
      }
      if (decoded is Map) {
        return Map<String, dynamic>.from(decoded);
      }
    } catch (_) {}

    return null;
  }

  static String _normalizeEmail(String email) => email.trim().toLowerCase();
}
