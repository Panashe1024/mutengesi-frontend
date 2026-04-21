import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:mutengesi/screens/login/login_widgets.dart';
import 'package:mutengesi/screens/test/test.dart';
import 'package:mutengesi/widgets/auth_footer.dart';
import 'package:mutengesi/widgets/app_texture_overlay.dart';
import '../../constants/colors.dart';
import '../../constants/app_constants.dart';
import 'package:mutengesi/screens/auth/register_screen.dart';

class MutengesiLoginPage extends StatefulWidget {
  const MutengesiLoginPage({super.key});

  @override
  MutengesiLoginPageState createState() => MutengesiLoginPageState();
}

class MutengesiLoginPageState extends State<MutengesiLoginPage> {
  final LoginWidgetsMethods _widgetsMethods = LoginWidgetsMethods();
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  bool _obscurePassword = true;
  bool _authInProgress = false;
  bool _isLoading = false;

  void _normalizeEmailInput() {
    final normalized = _emailController.text.toLowerCase().replaceAll(
      RegExp(r'\s+'),
      '',
    );
    if (_emailController.text == normalized) {
      return;
    }
    _emailController.value = _emailController.value.copyWith(
      text: normalized,
      selection: TextSelection.collapsed(offset: normalized.length),
      composing: TextRange.empty,
    );
  }

  Future<void> _authenticateWithBiometrics() async {
    await _widgetsMethods.authenticateWithBiometrics(
      onAuthInProgress: (inProgress) {
        setState(() => _authInProgress = inProgress);
      },
      context: context,
    );
  }

  Future<void> _loginWithEmailAndPassword() async {
    await _widgetsMethods.loginWithEmailAndPassword(
      formKey: _formKey,
      email: _emailController.text,
      password: _passwordController.text,
      onLoading: (loading) {
        setState(() => _isLoading = loading);
      },
      context: context,
    );
  }

  void _togglePasswordVisibility() {
    setState(() => _obscurePassword = !_obscurePassword);
  }

  void _handleForgotPassword() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const CompaniesScreen()),
    );
  }

  void _openMarketPlace() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const CompaniesScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final bool isMobile = width < 600;
    final bool isTablet = width >= 600 && width < 1024;
    final bool isWeb = width >= 1024;

    return Scaffold(
      backgroundColor: kWhite,
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              vibrantOrange.withValues(alpha: 0.1),
              deepPurple.withValues(alpha: 0.15),
              darkPurple.withValues(alpha: 0.2),
              veryDarkPurple.withValues(alpha: 0.1),
            ],
          ),
        ),
        child: Stack(
          children: [
            Positioned.fill(
              child: AppTextureOverlay(
                opacity: isMobile ? 0.36 : 0.34,
                minIconAlpha: isMobile ? 0.4 : 0.38,
                maxIconAlpha: isMobile ? 0.66 : 0.62,
              ),
            ),
            Column(
              children: [
                // Top Header Section - Only show for Web/Tablet
                if (!isMobile)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 16,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          AppConstants.appName,
                          style: GoogleFonts.pacifico(
                            color: vibrantOrange,
                            fontSize: 30,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [deepPurple, vibrantOrange],
                            ),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            Icons.point_of_sale_rounded,
                            color: kWhite,
                            size: 32,
                          ),
                        ),
                      ],
                    ),
                  ),

                // Login Form Section
                Expanded(
                  child: Center(
                    child: Container(
                      width: isWeb || isTablet ? 400 : double.infinity,
                      padding: const EdgeInsets.all(24),
                      child: Form(
                        key: _formKey,
                        child: ListView(
                          shrinkWrap: true,
                          children: [
                            // MOBILE: Rounded container for logo + title + tagline
                            if (isMobile) ...[
                              ClipRRect(
                                borderRadius: BorderRadius.circular(16),
                                child: Container(
                                  margin: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 18,
                                    horizontal: 16,
                                  ),
                                  decoration: BoxDecoration(
                                    gradient: const LinearGradient(
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                      colors: [
                                        Color(0xFFF7F2EB),
                                        Color(0xFFF5ECE1),
                                        Color(0xFFF1E6D8),
                                      ],
                                    ),
                                    borderRadius: BorderRadius.circular(16),
                                    boxShadow: [
                                      BoxShadow(
                                        color: kBlack.withValues(alpha: 0.12),
                                        blurRadius: 8,
                                        offset: const Offset(0, 4),
                                      ),
                                    ],
                                  ),
                                  child: Stack(
                                    children: [
                                      Positioned.fill(
                                        child: AppTextureOverlay(
                                          opacity: 0.18,
                                          minIconAlpha: 0.18,
                                          maxIconAlpha: 0.32,
                                        ),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 12,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Colors.white.withValues(
                                            alpha: 0.76,
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                        ),
                                        child: Column(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Container(
                                              padding: const EdgeInsets.all(12),
                                              decoration: const BoxDecoration(
                                                gradient: LinearGradient(
                                                  colors: [
                                                    vibrantOrange,
                                                    deepPurple,
                                                  ],
                                                ),
                                                shape: BoxShape.circle,
                                              ),
                                              child: const Icon(
                                                Icons.point_of_sale_rounded,
                                                color: kWhite,
                                                size: 40,
                                              ),
                                            ),
                                            const SizedBox(height: 12),
                                            Text(
                                              AppConstants.appName,
                                              style: GoogleFonts.pacifico(
                                                fontSize: 28,
                                                color: vibrantOrange,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              AppConstants.appTagline,
                                              style: GoogleFonts.inter(
                                                fontStyle: FontStyle.italic,
                                                fontSize: 13,
                                                color: veryDarkPurple
                                                    .withValues(alpha: 0.72),
                                              ),
                                              textAlign: TextAlign.center,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(height: 24),
                            ] else ...[
                              const SizedBox(height: 12),
                              Center(
                                child: Text(
                                  AppConstants.appTagline,
                                  style: GoogleFonts.poppins(
                                    fontStyle: FontStyle.italic,
                                    fontSize: 16,
                                    color: darkPurple,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 24),
                            ],

                            // Email field with validation
                            TextFormField(
                              controller: _emailController,
                              onChanged: (_) => _normalizeEmailInput(),
                              decoration: InputDecoration(
                                labelText: 'Email',
                                prefixIcon: Icon(
                                  Icons.email_outlined,
                                  color: deepPurple,
                                ),
                                filled: true,
                                fillColor: kWhite,
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide.none,
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide(
                                    color: vibrantOrange,
                                    width: 2,
                                  ),
                                ),
                                errorBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide(
                                    color: errorRed,
                                    width: 1,
                                  ),
                                ),
                                focusedErrorBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide(
                                    color: errorRed,
                                    width: 2,
                                  ),
                                ),
                              ),
                              keyboardType: TextInputType.emailAddress,
                              validator: (value) {
                                final text =
                                    value?.trim().toLowerCase().replaceAll(
                                      RegExp(r'\s+'),
                                      '',
                                    ) ??
                                    '';
                                if (text.isEmpty) {
                                  return AppConstants.emailRequired;
                                }
                                if (!_widgetsMethods.isValidEmail(text)) {
                                  return AppConstants.validEmailRequired;
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 16),

                            // Password field
                            TextFormField(
                              controller: _passwordController,
                              obscureText: _obscurePassword,
                              decoration: InputDecoration(
                                labelText: 'Password',
                                prefixIcon: Icon(
                                  Icons.fingerprint,
                                  color: deepPurple,
                                ),
                                suffixIcon: IconButton(
                                  icon: Icon(
                                    _obscurePassword
                                        ? Icons.visibility_off
                                        : Icons.visibility,
                                    color: deepPurple,
                                  ),
                                  onPressed: _togglePasswordVisibility,
                                ),
                                filled: true,
                                fillColor: kWhite,
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide.none,
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide(
                                    color: vibrantOrange,
                                    width: 2,
                                  ),
                                ),
                                errorBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide(
                                    color: errorRed,
                                    width: 1,
                                  ),
                                ),
                                focusedErrorBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide(
                                    color: errorRed,
                                    width: 2,
                                  ),
                                ),
                              ),
                              validator: (value) {
                                if (value == null || value.isEmpty) {
                                  return AppConstants.passwordRequired;
                                }
                                if (value.length < 6) {
                                  return AppConstants.passwordLength;
                                }
                                return null;
                              },
                            ),
                            Align(
                              alignment: Alignment.centerRight,
                              child: TextButton(
                                onPressed: _handleForgotPassword,
                                child: Text(
                                  "Forgot Password?",
                                  style: TextStyle(color: vibrantOrange),
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),

                            // Login button
                            ElevatedButton(
                              onPressed: _isLoading
                                  ? null
                                  : _loginWithEmailAndPassword,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: vibrantOrange,
                                foregroundColor: kWhite,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                padding: const EdgeInsets.symmetric(
                                  vertical: 16,
                                ),
                                elevation: 3,
                                shadowColor: vibrantOrange.withValues(
                                  alpha: 0.5,
                                ),
                              ),
                              child: _isLoading
                                  ? SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        valueColor:
                                            AlwaysStoppedAnimation<Color>(
                                              kWhite,
                                            ),
                                      ),
                                    )
                                  : Text(
                                      'Login',
                                      style: GoogleFonts.loveYaLikeASister(
                                        fontSize: 18,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                            ),
                            const SizedBox(height: 12),
                            OutlinedButton.icon(
                              onPressed: _isLoading ? null : _openMarketPlace,
                              icon: const Icon(Icons.storefront_rounded),
                              label: Text(
                                'Market Place',
                                style: GoogleFonts.inter(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.2,
                                ),
                              ),
                              style: OutlinedButton.styleFrom(
                                backgroundColor: Colors.white,
                                foregroundColor: deepPurple,
                                side: BorderSide(
                                  color: deepPurple.withValues(alpha: 0.35),
                                  width: 1.4,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                padding: const EdgeInsets.symmetric(
                                  vertical: 16,
                                ),
                              ),
                            ),
                            const SizedBox(height: 24),

                            Center(
                              child: Text(
                                "or continue with",
                                style: TextStyle(color: darkPurple),
                              ),
                            ),
                            const SizedBox(height: 16),

                            // Row with Google | Fingerprint | Facebook
                            Row(
                              children: [
                                // Google button (left)
                                Expanded(
                                  child: OutlinedButton.icon(
                                    onPressed: () {},
                                    icon: Icon(
                                      Icons.g_mobiledata,
                                      color: deepPurple,
                                    ),
                                    label: Text(
                                      "Google",
                                      style: TextStyle(color: deepPurple),
                                    ),
                                    style: OutlinedButton.styleFrom(
                                      side: BorderSide(
                                        color: deepPurple.withValues(
                                          alpha: 0.5,
                                        ),
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 14,
                                      ),
                                    ),
                                  ),
                                ),

                                const SizedBox(width: 12),

                                // Fingerprint button (middle)
                                SizedBox(
                                  width: 56,
                                  height: 56,
                                  child: ElevatedButton(
                                    onPressed: _authInProgress
                                        ? null
                                        : _authenticateWithBiometrics,
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: deepPurple,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      padding: EdgeInsets.zero,
                                      elevation: 2,
                                    ),
                                    child: _authInProgress
                                        ? SizedBox(
                                            width: 20,
                                            height: 20,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: kWhite,
                                            ),
                                          )
                                        : Icon(
                                            Icons.fingerprint,
                                            color: kWhite,
                                            size: 32,
                                          ),
                                  ),
                                ),

                                const SizedBox(width: 12),

                                // Facebook button (right)
                                Expanded(
                                  child: OutlinedButton.icon(
                                    onPressed: () {},
                                    icon: Icon(
                                      Icons.facebook,
                                      color: deepPurple,
                                    ),
                                    label: Text(
                                      "Facebook",
                                      style: TextStyle(color: deepPurple),
                                    ),
                                    style: OutlinedButton.styleFrom(
                                      side: BorderSide(
                                        color: deepPurple.withValues(
                                          alpha: 0.5,
                                        ),
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 14,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),

                            const SizedBox(height: 24),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  "Don't have an account?",
                                  style: TextStyle(color: darkPurple),
                                ),
                                // In the Row where it says "Don't have an account?"
                                TextButton(
                                  onPressed: () {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (context) =>
                                            const RegisterScreen(),
                                      ),
                                    );
                                  },
                                  child: Text(
                                    "Sign Up",
                                    style: TextStyle(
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

                const AuthFooter(),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }
}
