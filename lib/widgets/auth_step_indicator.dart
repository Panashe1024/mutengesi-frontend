import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../constants/colors.dart';
import '../screens/auth/register_screen.dart';
import '../screens/auth/otp_verification_screen.dart';

class AuthStepIndicator extends StatelessWidget {
  final int currentStep; // 0 for register, 1 for OTP
  final String? email; // Required when navigating to OTP

  const AuthStepIndicator({
    super.key,
    required this.currentStep,
    this.email,
  });

  @override
  Widget build(BuildContext context) {
    final steps = ['Sign Up', 'Verify'];

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(steps.length, (index) {
        final isActive = index == currentStep;
        final isPast = index < currentStep; // Not used but could be styled differently

        return GestureDetector(
          onTap: () {
            if (index == currentStep) return; // Already on this step

            if (index == 0) {
              // Navigate to Register
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(
                  builder: (context) => const RegisterScreen(),
                ),
              );
            } else if (index == 1 && email != null) {
              // Navigate to OTP
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(
                  builder: (context) => OtpVerificationScreen(email: email!),
                ),
              );
            }
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(
              children: [
                // Dot
                Container(
                  width: isActive ? 12 : 8,
                  height: isActive ? 12 : 8,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isActive ? vibrantOrange : Colors.grey[400],
                    border: isActive
                        ? null
                        : Border.all(color: Colors.grey[600]!, width: 1.5),
                  ),
                ),
                const SizedBox(width: 4),
                // Label
                Text(
                  steps[index],
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    fontWeight: isActive ? FontWeight.w600 : FontWeight.normal,
                    color: isActive ? vibrantOrange : Colors.grey[600],
                  ),
                ),
              ],
            ),
          ),
        );
      }),
    );
  }
}
