class ApiConstants {
  static const String baseUrl = 'http://localhost/mutengesi/public/api'; // Change to your actual URL

  // Auth endpoints
  static const String register = '$baseUrl/auth/register';
  static const String verifyOtp = '$baseUrl/auth/verify-otp';
  static const String resendOtp = '$baseUrl/auth/resend-otp';
  static const String login = '$baseUrl/auth/login';
  static const String me = '$baseUrl/auth/me';
  static const String logout = '$baseUrl/auth/logout';
  static const String owners = '$baseUrl/owners';
  static const String business = '$baseUrl/businesses';
  static const String branches = '$baseUrl/branches';
}