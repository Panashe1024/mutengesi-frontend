import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:pin_code_fields/pin_code_fields.dart';
import '../../constants/colors.dart';
import '../../services/auth_service.dart';
import '../../services/auth_storage.dart';
import '../../constants/dialog.dart';
import '../home_screen.dart';
import '../../screens/onboarding/personal_details_screen.dart';
import '../../screens/onboarding/onboarding_router.dart'; // for router, but fallback exists
import '../../widgets/auth_footer.dart';
import '../../widgets/app_texture_overlay.dart';
import '../../widgets/modern_back_button.dart';
import '../../widgets/onboarding_header_line.dart';
import '../../widgets/step_indicator.dart';

class OtpVerificationScreen extends StatefulWidget {
  final String email;
  final int? initialResendCooldownSeconds;

  const OtpVerificationScreen({
    super.key,
    required this.email,
    this.initialResendCooldownSeconds,
  });

  @override
  State<OtpVerificationScreen> createState() => _OtpVerificationScreenState();
}

class _OtpVerificationScreenState extends State<OtpVerificationScreen>
    with SingleTickerProviderStateMixin {
  final AuthService _authService = AuthService();
  final TextEditingController _otpController = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  bool _isLoading = false;
  bool _isResendLoading = false;
  int _secondsRemaining = 60;
  Timer? _timer;
  bool _canResend = false;

  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;

  void _cancelTimer() {
    _timer?.cancel();
    _timer = null;
  }

  @override
  void initState() {
    super.initState();
    _startTimer(seconds: widget.initialResendCooldownSeconds ?? 60);

    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeIn),
    );
    _animationController.forward();
  }

  void _startTimer({int seconds = 60}) {
    final safeSeconds = seconds < 0 ? 0 : seconds;
    if (!mounted) return;
    _cancelTimer();
    setState(() {
      _canResend = safeSeconds == 0;
      _secondsRemaining = safeSeconds;
    });
    if (safeSeconds == 0) {
      return;
    }
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        _cancelTimer();
        return;
      }
      final nextValue = _secondsRemaining - 1;
      if (nextValue <= 0) {
        _cancelTimer();
        if (!mounted) return;
        setState(() {
          _secondsRemaining = 0;
          _canResend = true;
        });
      } else {
        if (!mounted) return;
        setState(() => _secondsRemaining = nextValue);
      }
    });
  }

  @override
  void dispose() {
    _cancelTimer();
    _otpController.dispose();
    _animationController.dispose();
    super.dispose();
  }

  Future<void> _verifyOtp() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    final result = await _authService.verifyOtp(
      email: widget.email,
      otp: _otpController.text.trim(),
    );

    if (!mounted) return;
    setState(() => _isLoading = false);

    if (result['success']) {
      _cancelTimer();
      if (!_authService.isAccountActive(result)) {
        SuccessDialog.showCenteredDialog(
          context: context,
          title: 'Message',
          message:
              result['message']?.toString() ??
              'Your account is inactive and cannot log in right now.',
          icon: Icons.error_outline,
          iconColor: errorRed,
        );
        return;
      }

      if (_authService.isRegistrationComplete(result) &&
          _authService.isAccountActive(result)) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => const HomeScreen()),
        );
        return;
      }

      // Try to use onboarding data if available (for resume flow)
      if (result['data'] != null && result['data']['onboarding'] != null) {
        final onboarding = await AuthStorage.mergeOnboardingDrafts(
          email: widget.email,
          onboardingData: result['data']['onboarding'] as Map<String, dynamic>?,
        );
        if (!mounted) return;
        final nextScreen = OnboardingRouter.getScreen(
          currentStep: onboarding['current_step'],
          email: widget.email,
          businessReference:
              (onboarding['business_data']
                  as Map<String, dynamic>?)?['business_reference'],
          personalData: onboarding['personal_data'],
          businessData: onboarding['business_data'],
          branchesData: onboarding['branches_data'],
        );
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => nextScreen),
        );
      } else {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (context) =>
                PersonalDetailsScreen(email: widget.email, maxEnabledStep: 3),
          ),
        );
      }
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

  Future<void> _resendOtp() async {
    setState(() => _isResendLoading = true);

    final result = await _authService.resendOtp(email: widget.email);

    if (!mounted) return;
    setState(() => _isResendLoading = false);

    if (result['success']) {
      _startTimer();
    } else if (result['retry_after_seconds'] is int &&
        (result['retry_after_seconds'] as int) > 0) {
      _startTimer(seconds: result['retry_after_seconds'] as int);
      return;
    } else {
      SuccessDialog.showCenteredDialog(
        context: context,
        title: 'Message',
        message: result['message']?.toString() ?? '',
        icon: Icons.error_outline,
        iconColor: errorRed,
      );
    }

    if (result['success']) {
      SuccessDialog.showCenteredDialog(
        context: context,
        title: 'Message',
        message: result['message']?.toString() ?? '',
        icon: Icons.mark_email_read,
        iconColor: successGreen,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final pinContainerWidth = screenWidth > 700
        ? 320.0
        : (screenWidth - 72).clamp(220.0, 320.0).toDouble();
    final pinFieldWidth = ((pinContainerWidth - 28) / 6)
        .clamp(34.0, 44.0)
        .toDouble();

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
                  vibrantOrange.withValues(alpha: 0.05),
                  deepPurple.withValues(alpha: 0.08),
                  darkPurple.withValues(alpha: 0.1),
                  veryDarkPurple.withValues(alpha: 0.05),
                ],
              ),
            ),
          ),
          const Positioned.fill(
            child: AppTextureOverlay(
              opacity: 0.28,
              minIconAlpha: 0.34,
              maxIconAlpha: 0.58,
            ),
          ),
          SafeArea(
            bottom: false,
            child: Column(
              children: [
                SizedBox(
                  height: 68,
                  child: Stack(
                    children: [
                      ModernBackButton(
                        topOffset: 0,
                        onPressed: () => Navigator.pop(context),
                      ),
                      const Positioned(
                        top: 8,
                        left: 0,
                        right: 0,
                        child: StepIndicator(currentStep: 2),
                      ),
                    ],
                  ),
                ),
                const OnboardingHeaderLine(),
                const SizedBox(height: 8),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(24, 16, 24, 80),
                    child: Center(
                      child: Container(
                        constraints: const BoxConstraints(maxWidth: 500),
                        child: FadeTransition(
                          opacity: _fadeAnimation,
                          child: Container(
                            padding: const EdgeInsets.all(32),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.8),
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
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: deepPurple.withValues(alpha: 0.1),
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
                                SizedBox(
                                  width: pinContainerWidth,
                                  child: Container(
                                    height: 70,
                                    alignment: Alignment.center,
                                    child: Form(
                                      key: _formKey,
                                      child: PinCodeTextField(
                                        appContext: context,
                                        length: 6,
                                        autoDisposeControllers: false,
                                        controller: _otpController,
                                        keyboardType: TextInputType.number,
                                        animationType: AnimationType.fade,
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        pinTheme: PinTheme(
                                          shape: PinCodeFieldShape.box,
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                          fieldHeight: 48,
                                          fieldWidth: pinFieldWidth,
                                          activeFillColor: Colors.white,
                                          inactiveFillColor: Colors.grey[50],
                                          selectedFillColor: vibrantOrange
                                              .withValues(alpha: 0.1),
                                          activeColor: vibrantOrange,
                                          inactiveColor: deepPurple.withValues(
                                            alpha: 0.3,
                                          ),
                                          selectedColor: vibrantOrange,
                                        ),
                                        textStyle: const TextStyle(
                                          fontSize: 18,
                                          fontWeight: FontWeight.bold,
                                          color: deepPurple,
                                        ),
                                        enableActiveFill: true,
                                        validator: (value) {
                                          if (value == null ||
                                              value.length != 6) {
                                            return 'Enter a valid 6-digit OTP';
                                          }
                                          return null;
                                        },
                                        onChanged: (value) {},
                                      ),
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
                                        ? const CircularProgressIndicator(
                                            color: Colors.white,
                                          )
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
                                      _canResend
                                          ? "Didn't receive code? "
                                          : "Resend code in $_secondsRemaining s",
                                      style: TextStyle(color: Colors.grey[600]),
                                    ),
                                    if (_canResend)
                                      GestureDetector(
                                        onTap: _isResendLoading
                                            ? null
                                            : _resendOtp,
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
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: const AuthFooter(),
    );
  }
}
