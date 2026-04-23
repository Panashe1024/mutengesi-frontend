class ApiConstants {
  static const String live = 'https://mtn-service.varoti.net';
  static const String local = 'http://localhost/mutengesi-service';
  static const String baseUrl = '$local/public/api';

  // Auth endpoints
  static const String register = '$baseUrl/auth/register';
  static const String checkCredentials = '$baseUrl/auth/check-credentials';
  static const String updatePassword = '$baseUrl/auth/update-password';
  static const String verifyOtp = '$baseUrl/auth/verify-otp';
  static const String resendOtp = '$baseUrl/auth/resend-otp';
  static const String login = '$baseUrl/auth/login';
  static const String me = '$baseUrl/auth/me';
  static const String logout = '$baseUrl/auth/logout';
  static const String userDetails = '$baseUrl/user-details';
  static const String owners = userDetails;
  static const String business = '$baseUrl/businesses';
  static const String branches = '$baseUrl/branches';
  static const String onboardingStatus = '$baseUrl/onboarding/status';
  static const String onboardingPersonal = '$baseUrl/onboarding/personal';
  static const String onboardingBusiness = '$baseUrl/onboarding/business';
  static const String onboardingBranches = '$baseUrl/onboarding/branches';
  static const String onboardingConfirm = '$baseUrl/onboarding/confirm';
  static const String companies = '$baseUrl/companies';
  static const String productCategories = '$baseUrl/product-categories';
  static const String productUnits = '$baseUrl/product-units';
  static const String productBrands = '$baseUrl/product-brands';
  static const String products = '$baseUrl/products';

  static const String countryCities =
      'https://countriesnow.space/api/v0.1/countries/cities';
  static const String countryCitiesQuery =
      'https://countriesnow.space/api/v0.1/countries/cities/q';
}
