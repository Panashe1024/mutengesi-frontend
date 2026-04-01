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
    final businessDraft = await getBusinessDraft(email);
    final branchesDraft = await getBranchesDraft(email);
    final base = onboardingData == null
        ? <String, dynamic>{}
        : Map<String, dynamic>.from(onboardingData);

    base['business_data'] = {
      ...?(base['business_data'] as Map<String, dynamic>?),
      ...?businessDraft,
    };

    if (branchesDraft != null && branchesDraft.isNotEmpty) {
      final existingBranches = (base['branches_data'] as List?)
              ?.whereType<Map>()
              .map((item) => Map<String, dynamic>.from(item))
              .toList() ??
          <Map<String, dynamic>>[];

      if (existingBranches.isEmpty) {
        base['branches_data'] = branchesDraft;
      } else {
        final merged = <Map<String, dynamic>>[];
        final maxLength = existingBranches.length > branchesDraft.length
            ? existingBranches.length
            : branchesDraft.length;

        for (var i = 0; i < maxLength; i++) {
          final existing = i < existingBranches.length
              ? existingBranches[i]
              : <String, dynamic>{};
          final draft = i < branchesDraft.length
              ? branchesDraft[i]
              : <String, dynamic>{};
          merged.add({...existing, ...draft});
        }

        base['branches_data'] = merged;
      }
    }

    return base;
  }

  static Future<void> clearOnboardingDrafts(String email) async {
    final normalizedEmail = _normalizeEmail(email);
    await _storage.delete(key: '$_businessDraftPrefix$normalizedEmail');
    await _storage.delete(key: '$_branchesDraftPrefix$normalizedEmail');
  }

  static String _normalizeEmail(String email) => email.trim().toLowerCase();
}
