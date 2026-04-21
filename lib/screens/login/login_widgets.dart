import 'package:flutter/material.dart';
import 'package:local_auth/local_auth.dart';
import '../../constants/colors.dart';
import '../../constants/app_constants.dart';
import '../../constants/dialog.dart';
import '../../services/auth_service.dart';
import '../../services/auth_storage.dart';
import '../auth/otp_verification_screen.dart';
import '../home_screen.dart';
import '../onboarding/onboarding_router.dart';

class LoginWidgetsMethods {
  final LocalAuthentication _localAuth = LocalAuthentication();
  final AuthService _authService = AuthService();

  bool isValidEmail(String email) {
    return RegExp(r'^[^@]+@[^@]+\.[^@]+').hasMatch(email);
  }

  bool _hasResendCooldown(Map<String, dynamic> result) {
    final retryAfter = result['retry_after_seconds'];
    return retryAfter is int && retryAfter > 0;
  }

  bool _shouldRedirectToOtp(Map<String, dynamic> result) {
    return result['success'] == true ||
        result['needs_verification'] == true ||
        result['email_taken'] == true ||
        _hasResendCooldown(result);
  }

  Future<void> authenticateWithBiometrics({
    required Function(bool) onAuthInProgress,
    required BuildContext context,
  }) async {
    onAuthInProgress(true);

    try {
      final bool isDeviceSupported = await _localAuth.isDeviceSupported();
      final bool canCheckBiometrics = await _localAuth.canCheckBiometrics;

      List<BiometricType> availableBiometrics = <BiometricType>[];
      try {
        availableBiometrics = await _localAuth.getAvailableBiometrics();
      } catch (_) {}

      final bool hasBiometrics = availableBiometrics.isNotEmpty;

      if (!isDeviceSupported || !canCheckBiometrics || !hasBiometrics) {
        onAuthInProgress(false);
        if (!context.mounted) return;
        SuccessDialog.showCenteredDialog(
          context: context,
          title: 'Biometrics Not Available',
          message: AppConstants.biometricsNotAvailable,
          icon: Icons.fingerprint,
          iconColor: warningOrange,
        );
        return;
      }

      final bool didAuthenticate = await _localAuth.authenticate(
        localizedReason: AppConstants.biometricReason,
        options: const AuthenticationOptions(
          stickyAuth: true,
          biometricOnly: true,
          useErrorDialogs: true,
        ),
      );

      onAuthInProgress(false);

      if (!context.mounted) return;

      if (didAuthenticate) {
        SuccessDialog.showCenteredDialog(
          context: context,
          title: 'Success!',
          message: 'Fingerprint authentication successful.',
          icon: Icons.check_circle,
          iconColor: successGreen,
        );
      } else {
        SuccessDialog.showCenteredDialog(
          context: context,
          title: 'Authentication Failed',
          message: 'Fingerprint not recognized. Please try again.',
          icon: Icons.error,
          iconColor: errorRed,
        );
      }
    } catch (e) {
      onAuthInProgress(false);
      if (!context.mounted) return;
      SuccessDialog.showCenteredDialog(
        context: context,
        title: 'Biometric Error',
        message: 'Could not authenticate using biometrics: ${e.toString()}',
        icon: Icons.warning,
        iconColor: warningOrange,
      );
    }
  }

  Future<void> loginWithEmailAndPassword({
    required GlobalKey<FormState> formKey,
    required String email,
    required String password,
    required Function(bool) onLoading,
    required BuildContext context,
  }) async {
    if (!formKey.currentState!.validate()) return;

    onLoading(true);

    final trimmedEmail = email.trim().toLowerCase().replaceAll(
      RegExp(r'\s+'),
      '',
    );
    final result = await _authService.login(
      email: trimmedEmail,
      password: password,
    );

    if (result['success'] != true) {
      debugPrint('[Login] Login failed');
      debugPrint('[Login] Status: ${result['statusCode']}');
      debugPrint('[Login] Message: ${result['message']}');
      debugPrint('[Login] Raw body: ${result['rawBody']}');
    }

    onLoading(false);

    if (!context.mounted) return;

    if (result['success']) {
      if (!_authService.isAccountActive(result)) {
        _showMessage(
          context,
          result['message']?.toString() ??
              'Your account is currently inactive.',
        );
        return;
      }

      if (_authService.isRegistrationComplete(result)) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => const HomeScreen()),
        );
        return;
      }

      await _resumeOnboarding(
        context: context,
        email: trimmedEmail,
        fallbackOnboarding: result['data']?['onboarding'],
      );
    } else {
      if (result['needs_verification'] == true) {
        final resendResult = await _authService.resendOtp(email: trimmedEmail);

        if (!context.mounted) return;

        if (_shouldRedirectToOtp(resendResult)) {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(
              builder: (context) => OtpVerificationScreen(
                email: trimmedEmail,
                initialResendCooldownSeconds:
                    resendResult['retry_after_seconds'] as int?,
              ),
            ),
          );
          return;
        }

        _showMessage(
          context,
          resendResult['message']?.toString() ??
              result['message']?.toString() ??
              '',
        );
        return;
      }

      if (_authService.isRegistrationIncompleteResult(result)) {
        await _resumeOnboarding(
          context: context,
          email: trimmedEmail,
          fallbackOnboarding: result['data']?['onboarding'],
          emptyTokenMessage:
              result['message']?.toString() ??
              'Your registration is incomplete. Please continue onboarding from your verified session.',
        );
        return;
      }

      if (_authService.isInactiveAccountResult(result)) {
        _showMessage(
          context,
          result['message']?.toString() ??
              'Your account is inactive and cannot log in right now.',
        );
        return;
      }

      _showMessage(
        context,
        _authService.isInvalidCredentialsResult(result)
            ? 'Invalid email or password'
            : _safeUserMessage(result['message']?.toString()),
      );
    }
  }

  Future<void> _resumeOnboarding({
    required BuildContext context,
    required String email,
    dynamic fallbackOnboarding,
    String? emptyTokenMessage,
  }) async {
    final existingToken = await AuthStorage.getToken();
    if (existingToken == null || existingToken.isEmpty) {
      if (!context.mounted) return;
      _showMessage(
        context,
        emptyTokenMessage ??
            'Your registration is incomplete. Please verify your email and continue onboarding.',
      );
      return;
    }

    final statusResult = await _authService.getOnboardingStatus();
    if (!context.mounted) return;

    final onboardingData = statusResult['success'] == true
        ? statusResult['data']
        : fallbackOnboarding;

    if (onboardingData is! Map<String, dynamic>) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) =>
              OnboardingRouter.getScreen(currentStep: 0, email: email),
        ),
      );
      return;
    }

    final mergedOnboarding = await AuthStorage.mergeOnboardingDrafts(
      email: email,
      onboardingData: onboardingData,
    );
    if (!context.mounted) return;

    final nextScreen = OnboardingRouter.getScreen(
      currentStep: mergedOnboarding['current_step'] ?? 0,
      email: email,
      businessReference:
          (mergedOnboarding['business_data']
              as Map<String, dynamic>?)?['business_reference'],
      personalData: mergedOnboarding['personal_data'],
      businessData: mergedOnboarding['business_data'],
      branchesData: mergedOnboarding['branches_data'],
    );
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => nextScreen),
    );
  }

  void _showMessage(BuildContext context, String message) {
    SuccessDialog.showCenteredDialog(
      context: context,
      title: 'Message',
      message: _safeUserMessage(message),
      icon: Icons.error_outline,
      iconColor: errorRed,
    );
  }

  String _safeUserMessage(String? message) {
    final text = message?.trim() ?? '';
    if (text.isEmpty) {
      return 'Something went wrong. Please try again.';
    }

    final normalized = text.toLowerCase();
    if (normalized.startsWith('<!doctype html') ||
        normalized.startsWith('<html') ||
        normalized.contains('<body') ||
        normalized.contains('</html>')) {
      return 'The server returned an unexpected HTML page instead of a login response. Check the debug logs for the real error details.';
    }

    return text;
  }
}
