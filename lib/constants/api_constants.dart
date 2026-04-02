class ApiConstants {
  static const String baseUrl = 'http://localhost/mutengesi-service/public/api'; // Change to your actual URL

  // Auth endpoints
  static const String register = '$baseUrl/auth/register';
  static const String checkCredentials = '$baseUrl/auth/check-credentials';
  static const String updatePassword = '$baseUrl/auth/update-password';
  static const String verifyOtp = '$baseUrl/auth/verify-otp';
  static const String resendOtp = '$baseUrl/auth/resend-otp';
  static const String login = '$baseUrl/auth/login';
  static const String me = '$baseUrl/auth/me';
  static const String logout = '$baseUrl/auth/logout';
  static const String owners = '$baseUrl/owners';
  static const String business = '$baseUrl/businesses';
  static const String branches = '$baseUrl/branches';
  static const String onboardingStatus = '$baseUrl/onboarding/status';
  static const String onboardingPersonal = '$baseUrl/onboarding/personal';
  static const String onboardingBusiness = '$baseUrl/onboarding/business';
  static const String onboardingBranches = '$baseUrl/onboarding/branches';
  static const String onboardingConfirm = '$baseUrl/onboarding/confirm';

  static const String countryCities = 'https://countriesnow.space/api/v0.1/countries/cities';
  static const String countryCitiesQuery = 'https://countriesnow.space/api/v0.1/countries/cities/q';
}
