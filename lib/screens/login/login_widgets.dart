import 'package:flutter/material.dart';
import 'package:local_auth/local_auth.dart';
import '../../constants/colors.dart';
import '../../constants/app_constants.dart';
import '../../constants/dialog.dart';
import '../../services/auth_service.dart';
import '../auth/otp_verification_screen.dart';
import '../onboarding/onboarding_router.dart';

class LoginWidgetsMethods {
  final LocalAuthentication _localAuth = LocalAuthentication();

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
    final result = await AuthService().login(
      email: trimmedEmail,
      password: password,
    );

    onLoading(false);

    if (!context.mounted) return;

    if (result['success']) {
      final onboarding = result['data']?['onboarding'];
      final nextScreen = OnboardingRouter.getScreen(
        currentStep: onboarding?['current_step'] ?? 0,
        email: trimmedEmail,
        businessReference: onboarding?['business_data']?['business_reference'],
        personalData: onboarding?['personal_data'],
        businessData: onboarding?['business_data'],
        branchesData: onboarding?['branches_data'],
      );
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => nextScreen),
      );
    } else {
      // Check if the error indicates unverified email
      if (result['needs_verification'] == true) {
        final resendResult = await AuthService().resendOtp(email: trimmedEmail);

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

        SuccessDialog.showCenteredDialog(
          context: context,
          title: 'Message',
          message:
              resendResult['message']?.toString() ??
              result['message']?.toString() ??
              '',
          icon: Icons.error_outline,
          iconColor: errorRed,
        );
      } else {
        SuccessDialog.showCenteredDialog(
          context: context,
          title: 'Message',
          message: result['message']?.toString() ?? '',
          icon: Icons.error_outline,
          iconColor: errorRed,
        );
      }
    }
  }
}
