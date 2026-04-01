import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../constants/colors.dart';
import '../../constants/app_constants.dart';
import '../../services/auth_service.dart';
import '../../services/auth_storage.dart';
import '../../constants/dialog.dart';
import '../onboarding/onboarding_router.dart';
import 'otp_verification_screen.dart';
import '../../widgets/auth_footer.dart';
import '../../widgets/step_indicator.dart';
import '../../widgets/modern_back_button.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> with SingleTickerProviderStateMixin {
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
    'Manage your sales effortlessly',
    'Track inventory in real-time',
    'Grow your business with insights',
  ];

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
    _slideAnimation = Tween<Offset>(begin: const Offset(0, 0.2), end: Offset.zero).animate(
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

  Future<void> _register() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    final email = _emailController.text.trim();
    final password = _passwordController.text;

    final loginResult = await AuthService().login(
      email: email,
      password: password,
    );

    if (!mounted) return;

    if (loginResult['success'] == true) {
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
      final resendResult = await AuthService().resendOtp(email: email);
      setState(() => _isLoading = false);

      if (!mounted) return;

      if (resendResult['success'] == true) {
        _showOtpRedirectDialog(
          title: 'Message',
          message: resendResult['message']?.toString() ?? '',
          email: email,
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

    final result = await AuthService().register(
      email: email,
      password: password,
      passwordConfirmation: _confirmPasswordController.text,
    );

    setState(() => _isLoading = false);

    if (!mounted) return;

    if (result['success']) {
      _showOtpRedirectDialog(
        title: 'Message',
        message: result['message']?.toString() ?? '',
        email: email,
      );
    } else if (result['needs_verification'] == true) {
      _showOtpRedirectDialog(
        title: 'Message',
        message: result['message']?.toString() ?? '',
        email: email,
      );
    } else if (result['email_taken'] == true) {
      SuccessDialog.showCenteredDialog(
        context: context,
        title: 'Message',
        message: loginResult['message']?.toString() ?? '',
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

  void _showOtpRedirectDialog({
    required String title,
    required String message,
    required String email,
  }) {
    SuccessDialog.showCenteredDialog(
      context: context,
      title: title,
      message: message,
      icon: Icons.mark_email_read,
      iconColor: vibrantOrange,
      onPositivePressed: () {
        Navigator.of(context).pop();
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (context) => OtpVerificationScreen(email: email),
          ),
        );
      },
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
            (mergedOnboarding['business_data'] as Map<String, dynamic>?)?['business_reference'],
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

    _navigateFromOnboardingStatus(
      email: email,
      statusData: null,
    );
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
          (mergedData['business_data'] as Map<String, dynamic>?)?['business_reference'],
      personalData: mergedData['personal_data'],
      businessData: mergedData['business_data'],
      branchesData: mergedData['branches_data'],
    );
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => nextScreen),
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final isDesktop = size.width > 900;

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
          // Back button
          ModernBackButton(
            topOffset: 8,
            onPressed: () => Navigator.pop(context),
          ),
          // Step indicator (Step 1)
          const Positioned(
            top: 16,
            left: 0,
            right: 0,
            child: StepIndicator(currentStep: 1),
          ),
          // Main content
          Center(
            child: SingleChildScrollView(
              padding: EdgeInsets.only(
                top: 80,
                bottom: 80,
                left: isDesktop ? 32 : 16,
                right: isDesktop ? 32 : 16,
              ),
              child: Container(
                constraints: BoxConstraints(maxWidth: isDesktop ? 1200 : 500),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Left side - Image slider (desktop only)
                    if (isDesktop) ...[
                      Expanded(
                        flex: 4,
                        child: FadeTransition(
                          opacity: _fadeAnimation,
                          child: SlideTransition(
                            position: Tween<Offset>(
                              begin: const Offset(-0.1, 0),
                              end: Offset.zero,
                            ).animate(CurvedAnimation(
                              parent: _animationController,
                              curve: Curves.easeOut,
                            )),
                            child: Container(
                              margin: const EdgeInsets.only(right: 32),
                              height: 550,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(30),
                                boxShadow: [
                                  BoxShadow(
                                    color: deepPurple.withOpacity(0.15),
                                    blurRadius: 25,
                                    offset: const Offset(0, 10),
                                  ),
                                ],
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(30),
                                child: Stack(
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
                                              loadingBuilder: (context, child, loadingProgress) {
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
                                                  color: deepPurple.withOpacity(0.2),
                                                  child: Center(
                                                    child: Icon(
                                                      Icons.broken_image,
                                                      color: deepPurple,
                                                      size: 50,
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
                                                    veryDarkPurple.withOpacity(0.6),
                                                  ],
                                                ),
                                              ),
                                            ),
                                          ],
                                        );
                                      },
                                    ),
                                    Positioned(
                                      bottom: 30,
                                      left: 0,
                                      right: 0,
                                      child: Column(
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 20,
                                              vertical: 12,
                                            ),
                                            decoration: BoxDecoration(
                                              color: veryDarkPurple.withOpacity(0.7),
                                              borderRadius: BorderRadius.circular(30),
                                            ),
                                            child: Text(
                                              _sliderCaptions[_currentPage],
                                              style: GoogleFonts.poppins(
                                                color: Colors.white,
                                                fontSize: 16,
                                                fontWeight: FontWeight.w500,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(height: 12),
                                          Row(
                                            mainAxisAlignment: MainAxisAlignment.center,
                                            children: List.generate(
                                              _sliderImages.length,
                                              (index) => Container(
                                                width: 8,
                                                height: 8,
                                                margin: const EdgeInsets.symmetric(horizontal: 4),
                                                decoration: BoxDecoration(
                                                  shape: BoxShape.circle,
                                                  color: _currentPage == index
                                                      ? vibrantOrange
                                                      : Colors.white.withOpacity(0.5),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 32),
                    ],
                    // Right side - Registration form
                    Expanded(
                      flex: isDesktop ? 6 : 1,
                      child: FadeTransition(
                        opacity: _fadeAnimation,
                        child: SlideTransition(
                          position: _slideAnimation,
                          child: Container(
                            padding: EdgeInsets.all(isDesktop ? 40 : 24),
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
                                // Logo & app name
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
                                const SizedBox(height: 30),
                                Form(
                                  key: _formKey,
                                  child: Column(
                                    children: [
                                      // Email
                                      TextFormField(
                                        controller: _emailController,
                                        decoration: InputDecoration(
                                          labelText: 'Email',
                                          labelStyle: TextStyle(color: deepPurple.withOpacity(0.7)),
                                          prefixIcon: Icon(Icons.email_outlined, color: vibrantOrange),
                                          filled: true,
                                          fillColor: Colors.white,
                                          border: OutlineInputBorder(
                                            borderRadius: BorderRadius.circular(15),
                                            borderSide: BorderSide.none,
                                          ),
                                          focusedBorder: OutlineInputBorder(
                                            borderRadius: BorderRadius.circular(15),
                                            borderSide: BorderSide(color: vibrantOrange, width: 2),
                                          ),
                                        ),
                                        validator: (value) {
                                          if (value == null || value.isEmpty) return AppConstants.emailRequired;
                                          if (!RegExp(r'^[^@]+@[^@]+\.[^@]+').hasMatch(value)) {
                                            return AppConstants.validEmailRequired;
                                          }
                                          return null;
                                        },
                                      ),
                                      const SizedBox(height: 16),
                                      // Password
                                      TextFormField(
                                        controller: _passwordController,
                                        obscureText: _obscurePassword,
                                        decoration: InputDecoration(
                                          labelText: 'Password',
                                          labelStyle: TextStyle(color: deepPurple.withOpacity(0.7)),
                                          prefixIcon: Icon(Icons.lock_outline, color: vibrantOrange),
                                          suffixIcon: IconButton(
                                            icon: Icon(
                                              _obscurePassword ? Icons.visibility_off : Icons.visibility,
                                              color: deepPurple,
                                            ),
                                            onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                                          ),
                                          filled: true,
                                          fillColor: Colors.white,
                                          border: OutlineInputBorder(
                                            borderRadius: BorderRadius.circular(15),
                                            borderSide: BorderSide.none,
                                          ),
                                          focusedBorder: OutlineInputBorder(
                                            borderRadius: BorderRadius.circular(15),
                                            borderSide: BorderSide(color: vibrantOrange, width: 2),
                                          ),
                                        ),
                                        validator: (value) {
                                          if (value == null || value.isEmpty) return AppConstants.passwordRequired;
                                          if (value.length < 6) return AppConstants.passwordLength;
                                          return null;
                                        },
                                      ),
                                      const SizedBox(height: 16),
                                      // Confirm Password
                                      TextFormField(
                                        controller: _confirmPasswordController,
                                        obscureText: _obscureConfirmPassword,
                                        decoration: InputDecoration(
                                          labelText: 'Confirm Password',
                                          labelStyle: TextStyle(color: deepPurple.withOpacity(0.7)),
                                          prefixIcon: Icon(Icons.lock_outline, color: vibrantOrange),
                                          suffixIcon: IconButton(
                                            icon: Icon(
                                              _obscureConfirmPassword ? Icons.visibility_off : Icons.visibility,
                                              color: deepPurple,
                                            ),
                                            onPressed: () => setState(() => _obscureConfirmPassword = !_obscureConfirmPassword),
                                          ),
                                          filled: true,
                                          fillColor: Colors.white,
                                          border: OutlineInputBorder(
                                            borderRadius: BorderRadius.circular(15),
                                            borderSide: BorderSide.none,
                                          ),
                                          focusedBorder: OutlineInputBorder(
                                            borderRadius: BorderRadius.circular(15),
                                            borderSide: BorderSide(color: vibrantOrange, width: 2),
                                          ),
                                        ),
                                        validator: (value) {
                                          if (value == null || value.isEmpty) return 'Please confirm your password';
                                          if (value != _passwordController.text) return 'Passwords do not match';
                                          return null;
                                        },
                                      ),
                                      const SizedBox(height: 30),
                                      // Register button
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
                                              ? const CircularProgressIndicator(color: Colors.white)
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
                                // Login link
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
                      ),
                    ),
                  ],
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
