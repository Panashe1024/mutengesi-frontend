import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

enum ScanSoundType { click, alert }

class ScanSoundSettings {
  const ScanSoundSettings({required this.enabled, required this.type});

  final bool enabled;
  final ScanSoundType type;

  ScanSoundSettings copyWith({bool? enabled, ScanSoundType? type}) {
    return ScanSoundSettings(
      enabled: enabled ?? this.enabled,
      type: type ?? this.type,
    );
  }
}

class ScanSoundService {
  static const FlutterSecureStorage _storage = FlutterSecureStorage();
  static const String _enabledKey = 'scan_sound_enabled';
  static const String _typeKey = 'scan_sound_type';

  static Future<ScanSoundSettings> loadSettings() async {
    final enabledRaw = await _storage.read(key: _enabledKey);
    final typeRaw = await _storage.read(key: _typeKey);

    return ScanSoundSettings(
      enabled: enabledRaw != 'false',
      type: _parseType(typeRaw),
    );
  }

  static Future<void> saveSettings(ScanSoundSettings settings) async {
    await _storage.write(
      key: _enabledKey,
      value: settings.enabled ? 'true' : 'false',
    );
    await _storage.write(key: _typeKey, value: settings.type.name);
  }

  static Future<void> setEnabled(bool enabled) async {
    final current = await loadSettings();
    await saveSettings(current.copyWith(enabled: enabled));
  }

  static Future<void> setType(ScanSoundType type) async {
    final current = await loadSettings();
    await saveSettings(current.copyWith(type: type));
  }

  static Future<void> playConfiguredSound() async {
    final settings = await loadSettings();
    if (!settings.enabled) return;
    await playSoundType(settings.type);
  }

  static Future<void> playSoundType(ScanSoundType type) async {
    try {
      await SystemSound.play(_systemSoundFor(type));
    } catch (_) {
      // Some platforms may ignore system sounds; scanning should still succeed.
    }
  }

  static String labelFor(ScanSoundType type) {
    switch (type) {
      case ScanSoundType.click:
        return 'Click';
      case ScanSoundType.alert:
        return 'Alert';
    }
  }

  static String descriptionFor(ScanSoundType type) {
    switch (type) {
      case ScanSoundType.click:
        return 'A light confirmation click after a successful scan.';
      case ScanSoundType.alert:
        return 'A stronger alert tone that is easier to notice.';
    }
  }

  static ScanSoundType _parseType(String? raw) {
    switch (raw) {
      case 'alert':
        return ScanSoundType.alert;
      case 'click':
      default:
        return ScanSoundType.click;
    }
  }

  static SystemSoundType _systemSoundFor(ScanSoundType type) {
    switch (type) {
      case ScanSoundType.click:
        return SystemSoundType.click;
      case ScanSoundType.alert:
        return SystemSoundType.alert;
    }
  }
}
