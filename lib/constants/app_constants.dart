// lib/constants/app_constants.dart
class AppConstants {
  static const String appName = "mutengesi";
  static const String appTagline = "kutengesa nehunyanzvi";
  static const String copyright = "© 2026 $appName";

  // Asset paths
  static const String textureImage = 'assets/textures/texture.jpg';

  // Validation messages
  static const String emailRequired = 'Please enter your email';
  static const String validEmailRequired = 'Please enter a valid email address';
  static const String passwordRequired = 'Please enter your password';
  static const String passwordLength = 'Password must be at least 6 characters';

  // Dialog messages
  static const String biometricsNotAvailable =
      'Your device does not support fingerprint authentication or no fingerprints are enrolled. Please use email/password to sign in or enroll fingerprints in your device settings.';
  static const String biometricReason =
      'Scan your fingerprint to sign in to $appName';
}
