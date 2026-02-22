import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:mutengesi/screens/admin/admin_shell.dart';
import 'package:mutengesi/screens/admin/dashboard.dart';
import 'package:mutengesi/screens/login/login_widgets.dart';
import 'package:mutengesi/screens/test/test.dart';
import '../../constants/colors.dart';
import '../../constants/app_constants.dart';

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
              vibrantOrange.withOpacity(0.1),
              deepPurple.withOpacity(0.15),
              darkPurple.withOpacity(0.2),
              veryDarkPurple.withOpacity(0.1),
            ],
          ),
        ),
        child: Column(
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
                        // MOBILE: Rounded container with texture background for logo + title + tagline
                        if (isMobile) ...[
                          ClipRRect(
                            borderRadius: BorderRadius.circular(16),
                            child: Container(
                              margin: const EdgeInsets.symmetric(horizontal: 8),
                              padding: const EdgeInsets.symmetric(
                                vertical: 18,
                                horizontal: 16,
                              ),
                              decoration: BoxDecoration(
                                image: const DecorationImage(
                                  image: AssetImage(AppConstants.textureImage),
                                  fit: BoxFit.cover,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: kBlack.withOpacity(0.12),
                                    blurRadius: 8,
                                    offset: const Offset(0, 4),
                                  ),
                                ],
                              ),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 12,
                                ),
                                decoration: BoxDecoration(
                                  color: veryDarkPurple.withOpacity(0.4),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(12),
                                      decoration: BoxDecoration(
                                        gradient: LinearGradient(
                                          colors: [vibrantOrange, deepPurple],
                                        ),
                                        shape: BoxShape.circle,
                                      ),
                                      child: Icon(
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
                                        shadows: [
                                          Shadow(
                                            color: veryDarkPurple.withOpacity(
                                              0.8,
                                            ),
                                            blurRadius: 6,
                                            offset: const Offset(0, 2),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      AppConstants.appTagline,
                                      style: TextStyle(
                                        fontStyle: FontStyle.italic,
                                        fontSize: 13,
                                        color: white70,
                                      ),
                                      textAlign: TextAlign.center,
                                    ),
                                  ],
                                ),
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
                              borderSide: BorderSide(color: errorRed, width: 1),
                            ),
                            focusedErrorBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(color: errorRed, width: 2),
                            ),
                          ),
                          keyboardType: TextInputType.emailAddress,
                          validator: (value) {
                            if (value == null || value.isEmpty) {
                              return AppConstants.emailRequired;
                            }
                            if (!_widgetsMethods.isValidEmail(value)) {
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
                              borderSide: BorderSide(color: errorRed, width: 1),
                            ),
                            focusedErrorBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(color: errorRed, width: 2),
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
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            elevation: 3,
                            shadowColor: vibrantOrange.withOpacity(0.5),
                          ),
                          child: _isLoading
                              ? SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    valueColor: AlwaysStoppedAnimation<Color>(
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
                                    color: deepPurple.withOpacity(0.5),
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
                                icon: Icon(Icons.facebook, color: deepPurple),
                                label: Text(
                                  "Facebook",
                                  style: TextStyle(color: deepPurple),
                                ),
                                style: OutlinedButton.styleFrom(
                                  side: BorderSide(
                                    color: deepPurple.withOpacity(0.5),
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
                            TextButton(
                              onPressed: () {
                                Navigator.pushReplacement(
                                  context,
                                  MaterialPageRoute(
                                    builder: (context) =>
                                        const AdminShell(),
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

            // Footer Section
            Container(
              width: double.infinity,
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: [veryDarkPurple, darkPurple]),
              ),
              padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 24),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final isMobileFooter = constraints.maxWidth < 600;
                  return Row(
                    mainAxisAlignment: isMobileFooter
                        ? MainAxisAlignment.center
                        : MainAxisAlignment.spaceBetween,
                    children: [
                      if (!isMobileFooter)
                        Text(
                          AppConstants.copyright,
                          style: TextStyle(
                            color: vibrantOrange,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      Wrap(
                        spacing: 16,
                        children: [
                          IconButton(
                            icon: FaIcon(
                              FontAwesomeIcons.instagram,
                              color: vibrantOrange,
                            ),
                            onPressed: () {},
                          ),
                          IconButton(
                            icon: FaIcon(
                              FontAwesomeIcons.whatsapp,
                              color: vibrantOrange,
                            ),
                            onPressed: () {},
                          ),

                          IconButton(
                            icon: FaIcon(
                              FontAwesomeIcons.facebook,
                              color: deepPurple.withOpacity(0.8),
                            ),
                            onPressed: () {},
                          ),
                          IconButton(
                            icon: FaIcon(
                              FontAwesomeIcons.tiktok,
                              color: kWhite,
                            ),
                            onPressed: () {},
                          ),
                          IconButton(
                            icon: FaIcon(
                              FontAwesomeIcons.youtube,
                              color: kWhite,
                            ),
                            onPressed: () {},
                          ),
                        ],
                      ),
                    ],
                  );
                },
              ),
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
