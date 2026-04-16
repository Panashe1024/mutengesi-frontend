import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../constants/colors.dart';
import '../../constants/app_constants.dart';
import '../../services/auth_service.dart';
import '../../services/auth_storage.dart';
import '../../constants/dialog.dart';
import '../home_screen.dart';
import '../onboarding/onboarding_router.dart';
import 'otp_verification_screen.dart';
import '../../widgets/auth_footer.dart';
import '../../widgets/app_texture_overlay.dart';
import '../../widgets/onboarding_header_line.dart';
import '../../widgets/step_indicator.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen>
    with SingleTickerProviderStateMixin {
  final AuthService _authService = AuthService();
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  bool _isLoading = false;

  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;

  final PageController _pageController = PageController();
  int _currentPage = 0;

  final List<String> _sliderImages = [
    'https://images.unsplash.com/photo-1556742049-0cfed4f6a45d?ixlib=rb-1.2.1&auto=format&fit=crop&w=800&q=80',
    'https://images.unsplash.com/photo-1556740758-90de374c12ad?ixlib=rb-1.2.1&auto=format&fit=crop&w=800&q=80',
    'https://images.unsplash.com/photo-1556740738-b6a63e27c4df?ixlib=rb-1.2.1&auto=format&fit=crop&w=800&q=80',
  ];

  final List<String> _sliderCaptions = [
    'Run sales with less friction',
    'Keep stock and branches aligned',
    'Set up faster and start selling',
  ];

  void _normalizeEmailInput() {
    final lowercase = _emailController.text.toLowerCase().replaceAll(
      RegExp(r'\s+'),
      '',
    );
    if (_emailController.text == lowercase) return;
    _emailController.value = _emailController.value.copyWith(
      text: lowercase,
      selection: TextSelection.collapsed(offset: lowercase.length),
      composing: TextRange.empty,
    );
  }

  String? _validatePassword(String? value) {
    final text = value ?? '';
    if (text.isEmpty) return AppConstants.passwordRequired;
    if (text.length < 8) return 'Password must be at least 8 characters';
    if (!RegExp(r'[A-Z]').hasMatch(text)) {
      return 'Include at least one uppercase letter';
    }
    if (!RegExp(r'[0-9]').hasMatch(text)) return 'Include at least one number';
    if (!RegExp(r'[!@#$%^&*(),.?\":{}|<>_\-\\/\[\];+=~`]').hasMatch(text)) {
      return 'Include at least one special character';
    }
    return null;
  }

  double _passwordStrength(String password) {
    if (password.isEmpty) return 0;
    if (password.length < 8) {
      return (password.length / 8) * 0.2;
    }

    var score = 0.4;
    if (RegExp(r'[A-Z]').hasMatch(password)) score += 0.2;
    if (RegExp(r'[0-9]').hasMatch(password)) score += 0.2;
    if (RegExp(r'[!@#$%^&*(),.?\":{}|<>_\-\\/\[\];+=~`]').hasMatch(password)) {
      score += 0.2;
    }
    return score.clamp(0, 1).toDouble();
  }

  String _passwordStrengthLabel(String password) {
    final strength = _passwordStrength(password);
    if (password.isEmpty) {
      return 'Use 8+ chars, 1 uppercase, 1 number, 1 symbol';
    }
    if (password.length < 8) return 'Too short';
    if (strength <= 0.25) return 'Weak password';
    if (strength <= 0.5) return 'Fair password';
    if (strength <= 0.75) return 'Good password';
    return 'Strong password';
  }

  Color _passwordStrengthColor(String password) {
    final strength = _passwordStrength(password);
    if (strength <= 0.25) return errorRed;
    if (strength <= 0.5) return Colors.orange;
    if (strength <= 0.75) return vibrantOrange;
    return successGreen;
  }

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeIn),
    );
    _slideAnimation =
        Tween<Offset>(begin: const Offset(0, 0.2), end: Offset.zero).animate(
          CurvedAnimation(parent: _animationController, curve: Curves.easeOut),
        );
    _animationController.forward();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _startSliderAutoScroll();
    });
  }

  void _startSliderAutoScroll() {
    Future.delayed(const Duration(seconds: 3), () {
      if (!mounted) return;
      if (_pageController.hasClients) {
        if (_currentPage < _sliderImages.length - 1) {
          _pageController.nextPage(
            duration: const Duration(milliseconds: 500),
            curve: Curves.easeInOut,
          );
        } else {
          _pageController.animateToPage(
            0,
            duration: const Duration(milliseconds: 500),
            curve: Curves.easeInOut,
          );
        }
        _startSliderAutoScroll();
      }
    });
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _animationController.dispose();
    _pageController.dispose();
    super.dispose();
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

  Future<void> _register() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    final email = _emailController.text.trim();
    final password = _passwordController.text;

    final credentialCheck = await _authService.checkCredentials(email: email);

    if (!mounted) return;

    if (credentialCheck['success'] != true) {
      setState(() => _isLoading = false);
      SuccessDialog.showCenteredDialog(
        context: context,
        title: 'Message',
        message: credentialCheck['message']?.toString() ?? '',
        icon: Icons.error_outline,
        iconColor: errorRed,
      );
      return;
    }

    final isValidCredentialEmail = credentialCheck['data']?['is_valid'] == true;

    if (!isValidCredentialEmail) {
      final updatePasswordResult = await _authService.updatePassword(
        email: email,
        password: password,
        passwordConfirmation: _confirmPasswordController.text,
      );

      if (!mounted) return;

      if (updatePasswordResult['success'] == true) {
        final resendResult = await _authService.resendOtp(email: email);

        if (!mounted) return;

        setState(() => _isLoading = false);
        if (_shouldRedirectToOtp(resendResult)) {
          _goToOtpScreen(
            email,
            resendCooldownSeconds: resendResult['retry_after_seconds'] as int?,
          );
        } else {
          SuccessDialog.showCenteredDialog(
            context: context,
            title: 'Message',
            message: resendResult['message']?.toString() ?? '',
            icon: Icons.error_outline,
            iconColor: errorRed,
          );
        }
        return;
      }

      final resendResult = await _authService.resendOtp(email: email);

      if (!mounted) return;

      if (_shouldRedirectToOtp(resendResult)) {
        setState(() => _isLoading = false);
        _goToOtpScreen(
          email,
          resendCooldownSeconds: resendResult['retry_after_seconds'] as int?,
        );
        return;
      }

      final result = await _authService.register(
        email: email,
        password: password,
        passwordConfirmation: _confirmPasswordController.text,
      );

      if (!mounted) return;

      if (_shouldRedirectToOtp(result)) {
        setState(() => _isLoading = false);
        _goToOtpScreen(
          email,
          resendCooldownSeconds: result['retry_after_seconds'] as int?,
        );
      } else {
        setState(() => _isLoading = false);
        SuccessDialog.showCenteredDialog(
          context: context,
          title: 'Message',
          message: result['message']?.toString() ?? '',
          icon: Icons.error_outline,
          iconColor: errorRed,
        );
      }
      return;
    }

    final loginResult = await _authService.login(
      email: email,
      password: password,
    );

    if (!mounted) return;

    if (loginResult['success'] == true) {
      if (!_authService.isAccountActive(loginResult)) {
        setState(() => _isLoading = false);
        if (!mounted) return;
        _showMessage(
          loginResult['message']?.toString() ??
              'Your account is inactive and cannot log in right now.',
        );
        return;
      }

      if (_authService.isRegistrationComplete(loginResult)) {
        setState(() => _isLoading = false);
        if (!mounted) return;
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => const HomeScreen()),
        );
        return;
      }

      final statusResult = await AuthService().getOnboardingStatus();
      setState(() => _isLoading = false);

      if (!mounted) return;

      if (statusResult['success'] == true) {
        _navigateFromOnboardingStatus(
          email: email,
          statusData: statusResult['data'],
        );
      } else {
        _navigateFromOnboardingData(
          email: email,
          onboarding: loginResult['data']?['onboarding'],
        );
      }
      return;
    }

    if (loginResult['needs_verification'] == true) {
      final resendResult = await _authService.resendOtp(email: email);
      setState(() => _isLoading = false);

      if (!mounted) return;

      if (_shouldRedirectToOtp(resendResult)) {
        _goToOtpScreen(
          email,
          resendCooldownSeconds: resendResult['retry_after_seconds'] as int?,
        );
      } else {
        SuccessDialog.showCenteredDialog(
          context: context,
          title: 'Message',
          message: resendResult['message']?.toString() ?? '',
          icon: Icons.error_outline,
          iconColor: errorRed,
        );
      }
      return;
    }

    if (_authService.isRegistrationIncompleteResult(loginResult)) {
      final existingToken = await AuthStorage.getToken();
      setState(() => _isLoading = false);

      if (!mounted) return;

      if (existingToken != null && existingToken.isNotEmpty) {
        final statusResult = await _authService.getOnboardingStatus();
        if (!mounted) return;
        if (statusResult['success'] == true) {
          _navigateFromOnboardingStatus(
            email: email,
            statusData: statusResult['data'],
          );
          return;
        }
      }

      _showMessage(
        loginResult['message']?.toString() ??
            'Your registration is incomplete. Please continue onboarding from your verified session.',
      );
      return;
    }

    if (_authService.isInactiveAccountResult(loginResult)) {
      setState(() => _isLoading = false);
      if (!mounted) return;
      _showMessage(
        loginResult['message']?.toString() ??
            'Your account is inactive and cannot log in right now.',
      );
      return;
    }

    setState(() => _isLoading = false);

    if (!mounted) return;

    _showMessage(
      _authService.isInvalidCredentialsResult(loginResult)
          ? 'Invalid email or password'
          : loginResult['message']?.toString() ?? '',
    );
  }

  void _goToOtpScreen(String email, {int? resendCooldownSeconds}) {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (context) => OtpVerificationScreen(
          email: email,
          initialResendCooldownSeconds: resendCooldownSeconds,
        ),
      ),
    );
  }

  void _navigateFromOnboardingData({
    required String email,
    required dynamic onboarding,
  }) async {
    if (onboarding is Map<String, dynamic>) {
      final mergedOnboarding = await AuthStorage.mergeOnboardingDrafts(
        email: email,
        onboardingData: onboarding,
      );
      if (!mounted) return;

      final nextScreen = OnboardingRouter.getScreen(
        currentStep: mergedOnboarding['current_step'] ?? 1,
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
      return;
    }

    _navigateFromOnboardingStatus(email: email, statusData: null);
  }

  void _navigateFromOnboardingStatus({
    required String email,
    required dynamic statusData,
  }) async {
    final data = statusData is Map<String, dynamic>
        ? statusData
        : <String, dynamic>{};
    final mergedData = await AuthStorage.mergeOnboardingDrafts(
      email: email,
      onboardingData: data,
    );
    if (!mounted) return;

    final nextScreen = OnboardingRouter.getScreen(
      currentStep: mergedData['current_step'] ?? 0,
      email: email,
      businessReference:
          (mergedData['business_data']
              as Map<String, dynamic>?)?['business_reference'],
      personalData: mergedData['personal_data'],
      businessData: mergedData['business_data'],
      branchesData: mergedData['branches_data'],
    );
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => nextScreen),
    );
  }

  void _showMessage(String message) {
    SuccessDialog.showCenteredDialog(
      context: context,
      title: 'Message',
      message: message,
      icon: Icons.error_outline,
      iconColor: errorRed,
    );
  }

  Widget _buildPromoChip(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
      ),
      child: Text(
        label,
        style: GoogleFonts.poppins(
          color: Colors.white,
          fontSize: 12,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }

  Widget _buildPromoPanel({required bool isTablet}) {
    return FadeTransition(
      opacity: _fadeAnimation,
      child: SlideTransition(
        position: Tween<Offset>(begin: const Offset(-0.1, 0), end: Offset.zero)
            .animate(
              CurvedAnimation(
                parent: _animationController,
                curve: Curves.easeOut,
              ),
            ),
        child: Container(
          margin: EdgeInsets.only(right: isTablet ? 20 : 32),
          padding: EdgeInsets.all(isTablet ? 22 : 28),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(34),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [deepPurple, darkPurple, veryDarkPurple],
            ),
            boxShadow: [
              BoxShadow(
                color: deepPurple.withValues(alpha: 0.18),
                blurRadius: 28,
                offset: const Offset(0, 16),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0.7, end: 1),
                duration: const Duration(milliseconds: 900),
                curve: Curves.easeOutBack,
                builder: (context, value, child) {
                  return Transform.scale(
                    scale: value,
                    alignment: Alignment.topLeft,
                    child: child,
                  );
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: vibrantOrange.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: vibrantOrange.withValues(alpha: 0.28),
                    ),
                  ),
                  child: Text(
                    'Simple setup',
                    style: GoogleFonts.poppins(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 22),
              RichText(
                text: TextSpan(
                  style: GoogleFonts.poppins(
                    height: 1.05,
                    fontSize: isTablet ? 28 : 34,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                  children: [
                    const TextSpan(text: 'Create your\n'),
                    TextSpan(
                      text: 'account',
                      style: TextStyle(color: vibrantOrange),
                    ),
                    const TextSpan(text: '\nfaster'),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  _buildPromoChip('Fast signup'),
                  _buildPromoChip('Branch ready'),
                  _buildPromoChip('Progress saved'),
                ],
              ),
              const SizedBox(height: 16),
              Container(
                height: isTablet ? 210 : 240,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(28),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.16),
                      blurRadius: 20,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(28),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      PageView.builder(
                        controller: _pageController,
                        itemCount: _sliderImages.length,
                        onPageChanged: (index) {
                          setState(() => _currentPage = index);
                        },
                        itemBuilder: (context, index) {
                          return Stack(
                            fit: StackFit.expand,
                            children: [
                              Image.network(
                                _sliderImages[index],
                                fit: BoxFit.cover,
                                loadingBuilder:
                                    (context, child, loadingProgress) {
                                      if (loadingProgress == null) return child;
                                      return Container(
                                        color: Colors.grey[300],
                                        child: const Center(
                                          child: CircularProgressIndicator(),
                                        ),
                                      );
                                    },
                                errorBuilder: (context, error, stackTrace) {
                                  return Container(
                                    color: deepPurple.withValues(alpha: 0.2),
                                    child: Center(
                                      child: Icon(
                                        Icons.broken_image,
                                        color: Colors.white.withValues(
                                          alpha: 0.8,
                                        ),
                                        size: 44,
                                      ),
                                    ),
                                  );
                                },
                              ),
                              Container(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [
                                      Colors.transparent,
                                      veryDarkPurple.withValues(alpha: 0.22),
                                      veryDarkPurple.withValues(alpha: 0.78),
                                    ],
                                  ),
                                ),
                              ),
                              Positioned(
                                left: 22,
                                right: 22,
                                bottom: 22,
                                child: TweenAnimationBuilder<double>(
                                  tween: Tween(begin: 12, end: 0),
                                  duration: const Duration(milliseconds: 500),
                                  curve: Curves.easeOut,
                                  builder: (context, value, child) {
                                    return Transform.translate(
                                      offset: Offset(0, value),
                                      child: child,
                                    );
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.all(16),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(
                                        alpha: 0.16,
                                      ),
                                      borderRadius: BorderRadius.circular(20),
                                      border: Border.all(
                                        color: Colors.white.withValues(
                                          alpha: 0.16,
                                        ),
                                      ),
                                    ),
                                    child: Text(
                                      _sliderCaptions[_currentPage],
                                      style: GoogleFonts.poppins(
                                        color: Colors.white,
                                        fontSize: 16,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                      Positioned(
                        top: 18,
                        right: 18,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: List.generate(
                              _sliderImages.length,
                              (index) => AnimatedContainer(
                                duration: const Duration(milliseconds: 250),
                                width: _currentPage == index ? 22 : 8,
                                height: 8,
                                margin: const EdgeInsets.symmetric(
                                  horizontal: 3,
                                ),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(999),
                                  color: _currentPage == index
                                      ? vibrantOrange
                                      : Colors.white.withValues(alpha: 0.55),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRegisterForm(bool isDesktop, bool isMobile) {
    return FadeTransition(
      opacity: _fadeAnimation,
      child: SlideTransition(
        position: _slideAnimation,
        child: Container(
          padding: EdgeInsets.all(isDesktop ? 40 : 24),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.84),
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
              if (isMobile)
                Align(
                  alignment: Alignment.topLeft,
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: _isLoading ? null : () => Navigator.pop(context),
                      borderRadius: BorderRadius.circular(999),
                      child: const SizedBox(
                        width: 40,
                        height: 40,
                        child: Icon(
                          Icons.first_page_rounded,
                          color: deepPurple,
                          size: 28,
                        ),
                      ),
                    ),
                  ),
                ),
              if (isMobile) const SizedBox(height: 4),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [vibrantOrange, deepPurple],
                      ),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.point_of_sale_rounded,
                      color: Colors.white,
                      size: 30,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    AppConstants.appName,
                    style: GoogleFonts.pacifico(
                      fontSize: 28,
                      color: deepPurple,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Text(
                'Create your account',
                style: GoogleFonts.poppins(
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                  color: darkPurple,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Start with your login details and we will take you through the rest.',
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(
                  fontSize: 13,
                  color: Colors.grey[600],
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 30),
              Form(
                key: _formKey,
                child: Column(
                  children: [
                    TextFormField(
                      controller: _emailController,
                      keyboardType: TextInputType.emailAddress,
                      autocorrect: false,
                      textCapitalization: TextCapitalization.none,
                      onChanged: (_) => _normalizeEmailInput(),
                      decoration: InputDecoration(
                        labelText: 'Email',
                        labelStyle: TextStyle(
                          color: deepPurple.withValues(alpha: 0.7),
                        ),
                        prefixIcon: Icon(
                          Icons.email_outlined,
                          color: vibrantOrange,
                        ),
                        filled: true,
                        fillColor: Colors.white,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(15),
                          borderSide: BorderSide.none,
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(15),
                          borderSide: BorderSide(
                            color: vibrantOrange,
                            width: 2,
                          ),
                        ),
                      ),
                      validator: (value) {
                        final text = value?.trim().toLowerCase() ?? '';
                        if (text.isEmpty) return AppConstants.emailRequired;
                        if (!RegExp(r'^[^@]+@[^@]+\.[^@]+').hasMatch(text)) {
                          return AppConstants.validEmailRequired;
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _passwordController,
                      obscureText: _obscurePassword,
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        labelText: 'Password',
                        hintText: 'Example: SecurePass1!',
                        labelStyle: TextStyle(
                          color: deepPurple.withValues(alpha: 0.7),
                        ),
                        prefixIcon: Icon(
                          Icons.lock_outline,
                          color: vibrantOrange,
                        ),
                        suffixIcon: IconButton(
                          icon: Icon(
                            _obscurePassword
                                ? Icons.visibility_off
                                : Icons.visibility,
                            color: deepPurple,
                          ),
                          onPressed: () => setState(
                            () => _obscurePassword = !_obscurePassword,
                          ),
                        ),
                        filled: true,
                        fillColor: Colors.white,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(15),
                          borderSide: BorderSide.none,
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(15),
                          borderSide: BorderSide(
                            color: vibrantOrange,
                            width: 2,
                          ),
                        ),
                      ),
                      validator: _validatePassword,
                    ),
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        _passwordStrengthLabel(_passwordController.text),
                        style: GoogleFonts.poppins(
                          fontSize: 11,
                          color: _passwordStrengthColor(
                            _passwordController.text,
                          ),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        minHeight: 6,
                        value: _passwordStrength(_passwordController.text),
                        backgroundColor: Colors.grey.shade200,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          _passwordStrengthColor(_passwordController.text),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Use at least 8 characters with an uppercase letter, a number, and a symbol.',
                        style: GoogleFonts.poppins(
                          fontSize: 11,
                          color: Colors.grey[600],
                          height: 1.4,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _confirmPasswordController,
                      obscureText: _obscureConfirmPassword,
                      decoration: InputDecoration(
                        labelText: 'Confirm Password',
                        labelStyle: TextStyle(
                          color: deepPurple.withValues(alpha: 0.7),
                        ),
                        prefixIcon: Icon(
                          Icons.lock_outline,
                          color: vibrantOrange,
                        ),
                        suffixIcon: IconButton(
                          icon: Icon(
                            _obscureConfirmPassword
                                ? Icons.visibility_off
                                : Icons.visibility,
                            color: deepPurple,
                          ),
                          onPressed: () => setState(
                            () => _obscureConfirmPassword =
                                !_obscureConfirmPassword,
                          ),
                        ),
                        filled: true,
                        fillColor: Colors.white,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(15),
                          borderSide: BorderSide.none,
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(15),
                          borderSide: BorderSide(
                            color: vibrantOrange,
                            width: 2,
                          ),
                        ),
                      ),
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'Please confirm your password';
                        }
                        final passwordError = _validatePassword(value);
                        if (passwordError != null) return passwordError;
                        if (value != _passwordController.text) {
                          return 'Passwords do not match';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 30),
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton(
                        onPressed: _isLoading ? null : _register,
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
                                'Sign Up',
                                style: GoogleFonts.poppins(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    "Already have an account? ",
                    style: TextStyle(color: Colors.grey[600]),
                  ),
                  GestureDetector(
                    onTap: () => Navigator.pop(context),
                    child: Text(
                      'Login',
                      style: GoogleFonts.poppins(
                        color: vibrantOrange,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final isMobile = size.width <= 760;
    final isDesktop = size.width > 1100;
    final isTablet = size.width > 760 && size.width <= 1100;
    final showPromoPanel = size.width > 760;

    return Scaffold(
      backgroundColor: Colors.white,
      body: Stack(
        children: [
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
                      if (!isMobile)
                        Positioned(
                          top: 8,
                          left: 16,
                          child: Material(
                            color: Colors.transparent,
                            child: InkWell(
                              onTap: _isLoading
                                  ? null
                                  : () => Navigator.pop(context),
                              borderRadius: BorderRadius.circular(999),
                              child: SizedBox(
                                width: 44,
                                height: 44,
                                child: Icon(
                                  Icons.first_page_rounded,
                                  color: _isLoading
                                      ? deepPurple.withValues(alpha: 0.35)
                                      : deepPurple,
                                  size: 28,
                                ),
                              ),
                            ),
                          ),
                        ),
                      const Align(
                        alignment: Alignment.topCenter,
                        child: Padding(
                          padding: EdgeInsets.only(top: 8),
                          child: StepIndicator(currentStep: 1),
                        ),
                      ),
                    ],
                  ),
                ),
                const OnboardingHeaderLine(),
                const SizedBox(height: 8),
                Expanded(
                  child: SingleChildScrollView(
                    padding: EdgeInsets.fromLTRB(
                      isDesktop ? 32 : 16,
                      16,
                      isDesktop ? 32 : 16,
                      80,
                    ),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: showPromoPanel ? 1200 : 500,
                        ),
                        child: IntrinsicHeight(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (showPromoPanel) ...[
                                Expanded(
                                  flex: isTablet ? 5 : 4,
                                  child: _buildPromoPanel(isTablet: isTablet),
                                ),
                                SizedBox(width: isTablet ? 20 : 32),
                              ],
                              Expanded(
                                flex: showPromoPanel ? (isTablet ? 5 : 6) : 1,
                                child: _buildRegisterForm(isDesktop, isMobile),
                              ),
                            ],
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
