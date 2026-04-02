import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'dart:convert';

class AuthStorage {
  static const FlutterSecureStorage _storage = FlutterSecureStorage();
  static const String _tokenKey = 'auth_token';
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

  static String _normalizeEmail(String email) => email.trim().toLowerCase();
}
