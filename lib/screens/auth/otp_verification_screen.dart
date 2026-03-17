import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:pin_code_fields/pin_code_fields.dart';
import '../../constants/colors.dart';
import '../../constants/app_constants.dart';
import '../../services/auth_service.dart';
import '../../constants/dialog.dart';
import '../../screens/home_screen.dart';
import '../../screens/onboarding/personal_details_screen.dart';
import '../../widgets/auth_footer.dart';
import '../../widgets/step_indicator.dart';

class OtpVerificationScreen extends StatefulWidget {
  final String email;

  const OtpVerificationScreen({super.key, required this.email});

  @override
  State<OtpVerificationScreen> createState() => _OtpVerificationScreenState();
}

class _OtpVerificationScreenState extends State<OtpVerificationScreen> with SingleTickerProviderStateMixin {
  final TextEditingController _otpController = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  bool _isLoading = false;
  bool _isResendLoading = false;
  int _secondsRemaining = 60;
  Timer? _timer;
  bool _canResend = false;

  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    _startTimer();

    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeIn),
    );
    _animationController.forward();
  }

  void _startTimer() {
    _canResend = false;
    _secondsRemaining = 60;
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_secondsRemaining == 0) {
        setState(() => _canResend = true);
        timer.cancel();
      } else {
        setState(() => _secondsRemaining--);
      }
    });
  }

  @override
  void dispose() {
    _otpController.dispose();
    _timer?.cancel();
    _animationController.dispose();
    super.dispose();
  }

  Future<void> _verifyOtp() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    final result = await AuthService().verifyOtp(
      email: widget.email,
      otp: _otpController.text.trim(),
    );

    setState(() => _isLoading = false);

    if (!mounted) return;

    if (result['success']) {
      // Success – navigate to Personal Details (step 3)
      SuccessDialog.showCenteredDialog(
        context: context,
        title: 'Success!',
        message: 'Your email has been verified. Please complete your profile.',
        icon: Icons.check_circle,
        iconColor: successGreen,
        onPositivePressed: () {
          Navigator.of(context).pop();
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(
              builder: (context) => PersonalDetailsScreen(email: widget.email),
            ),
          );
        },
      );
    } else {
      SuccessDialog.showCenteredDialog(
        context: context,
        title: 'Verification Failed',
        message: result['message'] ?? 'Invalid OTP. Please try again.',
        icon: Icons.error_outline,
        iconColor: errorRed,
      );
    }
  }

  Future<void> _resendOtp() async {
    setState(() => _isResendLoading = true);

    final result = await AuthService().resendOtp(email: widget.email);

    setState(() => _isResendLoading = false);

    if (!mounted) return;

    if (result['success']) {
      _startTimer();
      SuccessDialog.showCenteredDialog(
        context: context,
        title: 'OTP Resent',
        message: 'A new verification code has been sent to your email.',
        icon: Icons.mark_email_read,
        iconColor: successGreen,
      );
    } else {
      SuccessDialog.showCenteredDialog(
        context: context,
        title: 'Failed to Resend',
        message: result['message'] ?? 'Please try again later.',
        icon: Icons.error_outline,
        iconColor: errorRed,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Stack(
        children: [
          // Light gradient background
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  vibrantOrange.withOpacity(0.05),
                  deepPurple.withOpacity(0.08),
                  darkPurple.withOpacity(0.1),
                  veryDarkPurple.withOpacity(0.05),
                ],
              ),
            ),
          ),
          // Step indicator (Step 2)
          Positioned(
            top: 16,
            left: 0,
            right: 0,
            child: StepIndicator(currentStep: 2),
          ),
          SafeArea(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.only(top: 60), // space for step indicator
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: Container(
                    constraints: const BoxConstraints(maxWidth: 500),
                    child: FadeTransition(
                      opacity: _fadeAnimation,
                      child: Container(
                        padding: const EdgeInsets.all(32),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.8),
                          borderRadius: BorderRadius.circular(30),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black12,
                              blurRadius: 20,
                              offset: const Offset(0, 5),
                            ),
                          ],
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            // Logo
                            Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [vibrantOrange, deepPurple],
                                ),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.mark_email_read_rounded,
                                color: Colors.white,
                                size: 40,
                              ),
                            ),
                            const SizedBox(height: 20),
                            Text(
                              'Verify Your Email',
                              style: GoogleFonts.pacifico(
                                fontSize: 28,
                                color: deepPurple,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Enter the 6-digit code sent to',
                              style: GoogleFonts.poppins(
                                fontSize: 16,
                                color: Colors.grey[600],
                              ),
                            ),
                            const SizedBox(height: 4),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                              decoration: BoxDecoration(
                                color: deepPurple.withOpacity(0.1),
                                borderRadius: BorderRadius.circular(30),
                              ),
                              child: Text(
                                widget.email,
                                style: GoogleFonts.poppins(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                  color: deepPurple,
                                ),
                              ),
                            ),
                            const SizedBox(height: 40),

                            // Pin code field
                            Container(
                              height: 70,
                              alignment: Alignment.center,
                              child: Form(
                                key: _formKey,
                                child: PinCodeTextField(
                                  appContext: context,
                                  length: 6,
                                  controller: _otpController,
                                  keyboardType: TextInputType.number,
                                  animationType: AnimationType.fade,
                                  pinTheme: PinTheme(
                                    shape: PinCodeFieldShape.box,
                                    borderRadius: BorderRadius.circular(12),
                                    fieldHeight: 48,
                                    fieldWidth: 42,
                                    activeFillColor: Colors.white,
                                    inactiveFillColor: Colors.grey[50],
                                    selectedFillColor: vibrantOrange.withOpacity(0.1),
                                    activeColor: vibrantOrange,
                                    inactiveColor: deepPurple.withOpacity(0.3),
                                    selectedColor: vibrantOrange,
                                  ),
                                  textStyle: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                    color: deepPurple,
                                  ),
                                  enableActiveFill: true,
                                  validator: (value) {
                                    if (value == null || value.length != 6) {
                                      return 'Enter a valid 6-digit OTP';
                                    }
                                    return null;
                                  },
                                  onChanged: (value) {},
                                ),
                              ),
                            ),
                            const SizedBox(height: 30),

                            // Verify button
                            SizedBox(
                              width: double.infinity,
                              height: 50,
                              child: ElevatedButton(
                                onPressed: _isLoading ? null : _verifyOtp,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: vibrantOrange,
                                  foregroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(25),
                                  ),
                                  elevation: 3,
                                ),
                                child: _isLoading
                                    ? const CircularProgressIndicator(color: Colors.white)
                                    : Text(
                                        'Verify & Continue',
                                        style: GoogleFonts.poppins(
                                          fontSize: 16,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                              ),
                            ),
                            const SizedBox(height: 20),

                            // Resend section
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  _canResend ? "Didn't receive code? " : "Resend code in $_secondsRemaining s",
                                  style: TextStyle(color: Colors.grey[600]),
                                ),
                                if (_canResend)
                                  GestureDetector(
                                    onTap: _isResendLoading ? null : _resendOtp,
                                    child: Text(
                                      ' Resend',
                                      style: GoogleFonts.poppins(
                                        color: vibrantOrange,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 16,
                                      ),
                                    ),
                                  ),
                                if (_isResendLoading)
                                  Padding(
                                    padding: const EdgeInsets.only(left: 8),
                                    child: SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: vibrantOrange,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 30),

                            // Back to Register
                            TextButton.icon(
                              onPressed: () {
                                Navigator.pop(context);
                              },
                              icon: Icon(Icons.arrow_back, color: Colors.grey[600]),
                              label: Text(
                                'Back to Register',
                                style: TextStyle(color: Colors.grey[600]),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: const AuthFooter(),
    );
  }
}