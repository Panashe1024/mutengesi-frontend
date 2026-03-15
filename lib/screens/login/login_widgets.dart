import 'package:flutter/material.dart';
import 'package:local_auth/local_auth.dart';
import 'package:mutengesi/screens/home_screen.dart';
import '../../constants/colors.dart';
import '../../constants/app_constants.dart';
import '../../constants/dialog.dart';
import '../../services/auth_service.dart';
import '../admin/admin_shell.dart';

class LoginWidgetsMethods {
  final LocalAuthentication _localAuth = LocalAuthentication();

  bool isValidEmail(String email) {
    return RegExp(r'^[^@]+@[^@]+\.[^@]+').hasMatch(email);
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

// In LoginWidgetsMethods.dart
Future<void> loginWithEmailAndPassword({
  required GlobalKey<FormState> formKey,
  required String email,
  required String password,
  required Function(bool) onLoading,
  required BuildContext context,
}) async {
  if (!formKey.currentState!.validate()) return;

  onLoading(true);
  
  final result = await AuthService().login(email: email, password: password);
  
  onLoading(false);
  
  if (!context.mounted) return;
  
  if (result['success']) {
    SuccessDialog.showCenteredDialog(
      context: context,
      title: 'Success!',
      message: 'Login successful!',
      icon: Icons.check_circle,
      iconColor: successGreen,
      onPositivePressed: () {
        Navigator.of(context).pop();
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => const HomeScreen()),
        );
      },
    );
  } else {
    SuccessDialog.showCenteredDialog(
      context: context,
      title: 'Login Failed',
      message: result['message'] ?? 'Invalid credentials',
      icon: Icons.error_outline,
      iconColor: errorRed,
    );
  }
}
}
