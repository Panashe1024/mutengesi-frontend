import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../constants/colors.dart';
import '../../services/auth_service.dart';
import '../../services/auth_storage.dart';
import '../../constants/dialog.dart';
import 'personal_details_screen.dart';
import 'business_details_screen.dart';
import 'branch_details_screen.dart';
import '../../widgets/auth_footer.dart';
import '../../widgets/app_texture_overlay.dart';
import '../../widgets/modern_back_button.dart';
import '../../widgets/onboarding_header_line.dart';
import '../../widgets/step_indicator.dart';
import '../home_screen.dart';

class ReviewScreen extends StatefulWidget {
  final String email;
  final Map<String, dynamic>? personalDataForSave;
  final Map<String, dynamic>? businessDataForSave;
  final List<Map<String, dynamic>>? branchesDataForSave;
  final int maxEnabledStep;

  const ReviewScreen({
    super.key,
    required this.email,
    this.personalDataForSave,
    this.businessDataForSave,
    this.branchesDataForSave,
    this.maxEnabledStep = 6,
  });

  @override
  State<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends State<ReviewScreen>
    with SingleTickerProviderStateMixin {
  bool _isFetching = true;
  bool _isConfirming = false;
  String? _fetchError;

  // Draft data fetched from user_onboarding table
  Map<String, dynamic>? _personalData;
  Map<String, dynamic>? _businessData;
  List<dynamic>? _branchesData;

  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeIn),
    );
    _fetchDraftData();
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  // ── Fetch draft data from user_onboarding table ───────────────────────────

  Future<void> _fetchDraftData() async {
    setState(() {
      _isFetching = true;
      _fetchError = null;
    });

    final result = await AuthService().getOnboardingStatus();

    if (!mounted) return;

    if (result['success'] == true) {
      final data =
          result['data'] as Map<String, dynamic>? ?? <String, dynamic>{};
      setState(() {
        _personalData = data['personal_data'] as Map<String, dynamic>?;
        _businessData = data['business_data'] as Map<String, dynamic>?;
        _branchesData = data['branches_data'] as List<dynamic>?;
        _isFetching = false;
      });
      _animationController.forward();
    } else {
      setState(() {
        _fetchError = result['message']?.toString() ?? '';
        _isFetching = false;
      });
    }
  }

  // ── Confirm — backend moves draft to permanent tables ─────────────────────

  Future<void> _confirm() async {
    setState(() => _isConfirming = true);
    final authService = AuthService();
    final result = await authService.confirmOnboarding();
    if (!mounted) return;

    setState(() => _isConfirming = false);
    if (!mounted) return;

    if (result['success'] == true) {
      await AuthStorage.clearOnboardingDrafts(widget.email);
      if (!mounted) return;
      final registrationConfirmed = authService.isRegistrationComplete(result);
      final accountActive = authService.isAccountActive(result);
      SuccessDialog.showCenteredDialog(
        context: context,
        title: 'All done!',
        message: registrationConfirmed && accountActive
            ? result['message']?.toString() ?? ''
            : '${result['message']?.toString() ?? 'Onboarding confirmed.'}\n\nYour latest status response does not show a fully active registered account yet.',
        icon: Icons.check_circle,
        iconColor: successGreen,
        onPositivePressed: () {
          Navigator.of(context).pop();
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(builder: (_) => const HomeScreen()),
          );
        },
      );
      return;
    }

    SuccessDialog.showCenteredDialog(
      context: context,
      title: 'Failed',
      message: result['message']?.toString() ?? '',
      icon: Icons.error_outline,
      iconColor: errorRed,
    );
  }

  // ── UI helpers ─────────────────────────────────────────────────────────────

  Widget _sectionCard({
    required IconData icon,
    required String title,
    required List<_SummaryRow> rows,
    VoidCallback? onEdit,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: deepPurple.withValues(alpha: 0.08)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Card header
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  vibrantOrange.withValues(alpha: 0.12),
                  deepPurple.withValues(alpha: 0.08),
                ],
              ),
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(16),
              ),
            ),
            child: Row(
              children: [
                Icon(icon, color: vibrantOrange, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    title,
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: deepPurple,
                    ),
                  ),
                ),
                if (onEdit != null)
                  IconButton(
                    tooltip: 'Edit $title',
                    onPressed: onEdit,
                    icon: Icon(
                      Icons.edit_outlined,
                      color: deepPurple,
                      size: 20,
                    ),
                  ),
              ],
            ),
          ),
          // Data rows
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
            child: Column(
              children: rows.map((r) => _buildRow(r.label, r.value)).toList(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRow(String label, String? value) {
    final isEmpty = value == null || value.trim().isEmpty;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 130,
            child: Text(
              label,
              style: GoogleFonts.poppins(
                fontSize: 12,
                color: Colors.grey[500],
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              isEmpty ? '—' : value,
              style: GoogleFonts.poppins(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: isEmpty ? Colors.grey[400] : Colors.black87,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Section builders ───────────────────────────────────────────────────────

  Widget _buildPersonalSection() {
    final d = _personalData ?? {};
    return _sectionCard(
      icon: Icons.person_outline,
      title: 'Personal Details',
      onEdit: _goToPersonalDetails,
      rows: [
        _SummaryRow('First Name', d['first_name']),
        _SummaryRow('Last Name', d['last_name']),
        _SummaryRow('Email', widget.email),
        _SummaryRow('Phone 1', d['phone1']),
        _SummaryRow('Phone 2', d['phone2']),
      ],
    );
  }

  Widget _buildBusinessSection() {
    final d = _businessData ?? {};
    return _sectionCard(
      icon: Icons.business_center_outlined,
      title: 'Business Details',
      onEdit: _goToBusinessDetails,
      rows: [
        _SummaryRow('Business Name', d['business_name'] ?? d['name']),
        _SummaryRow('Email', d['email']),
        _SummaryRow('Phone', d['phone']),
        _SummaryRow('Website', d['website']),
        _SummaryRow('Country', d['country']),
      ],
    );
  }

  Widget _buildBranchSection() {
    final branches = _branchesData ?? [];
    if (branches.isEmpty) {
      return _sectionCard(
        icon: Icons.account_tree_outlined,
        title: 'Branch Details',
        onEdit: _goToBranchDetails,
        rows: [_SummaryRow('Branch', 'No branch data found')],
      );
    }
    final d = (branches.first as Map<String, dynamic>?) ?? {};
    return _sectionCard(
      icon: Icons.account_tree_outlined,
      title: 'Branch Details',
      onEdit: _goToBranchDetails,
      rows: [
        _SummaryRow('Branch Name', d['branch_name'] ?? d['name']),
        _SummaryRow('Branch Type', d['branch_type']),
        _SummaryRow('Employees', '${d['number_of_employees'] ?? ''}'),
        _SummaryRow('Address', d['address']),
        _SummaryRow('City', d['city']),
        _SummaryRow('Suburb', d['suburb']),
        _SummaryRow('Country', d['country']),
        _SummaryRow('Phone', d['phone_number'] ?? d['phone']),
        _SummaryRow('Email', d['email_address'] ?? d['email']),
      ],
    );
  }

  List<Map<String, dynamic>> _normalizedBranchesForSave() {
    final rawBranches = _branchesData;
    if (rawBranches == null || rawBranches.isEmpty) {
      return widget.branchesDataForSave ?? const <Map<String, dynamic>>[];
    }

    return rawBranches.whereType<Map>().map((branch) {
      final data = Map<String, dynamic>.from(
        branch.map((key, value) => MapEntry(key.toString(), value)),
      );

      final branchName = (data['branch_name'] ?? data['name'])?.toString();
      final phoneNumber = (data['phone_number'] ?? data['phone'])?.toString();
      final emailAddress = (data['email_address'] ?? data['email'])?.toString();

      if (branchName != null && branchName.isNotEmpty) {
        data.putIfAbsent('branch_name', () => branchName);
        data.putIfAbsent('name', () => branchName);
      }
      if (phoneNumber != null && phoneNumber.isNotEmpty) {
        data.putIfAbsent('phone_number', () => phoneNumber);
        data.putIfAbsent('phone', () => phoneNumber);
      }
      if (emailAddress != null && emailAddress.isNotEmpty) {
        data.putIfAbsent('email_address', () => emailAddress);
        data.putIfAbsent('email', () => emailAddress);
      }

      return data;
    }).toList();
  }

  void _goToPersonalDetails() {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => PersonalDetailsScreen(
          email: widget.email,
          initialData: _personalData,
          maxEnabledStep: widget.maxEnabledStep,
          businessDataForSave: _businessData,
          branchesDataForSave: _normalizedBranchesForSave(),
        ),
      ),
    );
  }

  void _goToBusinessDetails() {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => BusinessDetailsScreen(
          email: widget.email,
          initialData: _businessData,
          maxEnabledStep: widget.maxEnabledStep,
          branchesDataForSave: _normalizedBranchesForSave(),
        ),
      ),
    );
  }

  void _goToBranchDetails() {
    final branches = _normalizedBranchesForSave();
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => BranchDetailsScreen(
          email: widget.email,
          businessReference: _businessData?['business_reference']?.toString(),
          initialData: branches.isNotEmpty ? branches.first : null,
          businessDataForSave: _businessData,
          maxEnabledStep: widget.maxEnabledStep,
        ),
      ),
    );
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final isDesktop = size.width > 800;

    return Scaffold(
      backgroundColor: Colors.white,
      body: Stack(
        children: [
          // Background gradient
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
          const Positioned.fill(child: AppTextureOverlay()),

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
                      Positioned(
                        top: 8,
                        left: 0,
                        right: 0,
                        child: StepIndicator(
                          currentStep: 6,
                          email: widget.email,
                          allowNavigation: true,
                          maxEnabledStep: widget.maxEnabledStep,
                          personalDataOverride: widget.personalDataForSave,
                          businessDataOverride: widget.businessDataForSave,
                          branchesDataOverride: widget.branchesDataForSave,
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
                      child: Container(
                        constraints: const BoxConstraints(maxWidth: 520),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // ── Page header ──────────────────────────────────────
                            Container(
                              padding: EdgeInsets.all(isDesktop ? 36 : 24),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.85),
                                borderRadius: BorderRadius.circular(30),
                                boxShadow: const [
                                  BoxShadow(
                                    color: Colors.black12,
                                    blurRadius: 20,
                                    offset: Offset(0, 5),
                                  ),
                                ],
                              ),
                              child: Column(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(16),
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        colors: [vibrantOrange, deepPurple],
                                      ),
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(
                                      Icons.rate_review_outlined,
                                      color: Colors.white,
                                      size: 40,
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                  Text(
                                    'Review & Confirm',
                                    style: GoogleFonts.pacifico(
                                      fontSize: 26,
                                      color: deepPurple,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    'Check everything below — once you confirm, your data is saved permanently.',
                                    textAlign: TextAlign.center,
                                    style: GoogleFonts.poppins(
                                      fontSize: 13,
                                      color: Colors.grey[600],
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            const SizedBox(height: 24),

                            // ── Loading state ────────────────────────────────────
                            if (_isFetching)
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 48,
                                ),
                                child: Column(
                                  children: [
                                    CircularProgressIndicator(
                                      color: vibrantOrange,
                                    ),
                                    const SizedBox(height: 16),
                                    Text(
                                      'Loading your details…',
                                      style: GoogleFonts.poppins(
                                        fontSize: 14,
                                        color: Colors.grey[500],
                                      ),
                                    ),
                                  ],
                                ),
                              )
                            // ── Error state ──────────────────────────────────────
                            else if (_fetchError != null)
                              Container(
                                padding: const EdgeInsets.all(24),
                                decoration: BoxDecoration(
                                  color: errorRed.withValues(alpha: 0.07),
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                child: Column(
                                  children: [
                                    Icon(
                                      Icons.error_outline,
                                      color: errorRed,
                                      size: 40,
                                    ),
                                    const SizedBox(height: 12),
                                    Text(
                                      _fetchError!,
                                      textAlign: TextAlign.center,
                                      style: GoogleFonts.poppins(
                                        fontSize: 14,
                                        color: errorRed,
                                      ),
                                    ),
                                    const SizedBox(height: 16),
                                    TextButton.icon(
                                      onPressed: _fetchDraftData,
                                      icon: const Icon(Icons.refresh),
                                      label: Text(
                                        'Try again',
                                        style: GoogleFonts.poppins(
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      style: TextButton.styleFrom(
                                        foregroundColor: vibrantOrange,
                                      ),
                                    ),
                                  ],
                                ),
                              )
                            // ── Summary cards ────────────────────────────────────
                            else
                              FadeTransition(
                                opacity: _fadeAnimation,
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    _buildPersonalSection(),
                                    _buildBusinessSection(),
                                    _buildBranchSection(),
                                  ],
                                ),
                              ),

                            // ── Confirm button ───────────────────────────────────
                            if (!_isFetching && _fetchError == null) ...[
                              const SizedBox(height: 8),
                              Text(
                                'By confirming, your data will be saved permanently and cannot be undone.',
                                textAlign: TextAlign.center,
                                style: GoogleFonts.poppins(
                                  fontSize: 11,
                                  color: Colors.grey[400],
                                ),
                              ),
                              const SizedBox(height: 12),
                              SizedBox(
                                height: 52,
                                child: ElevatedButton(
                                  onPressed: _isConfirming ? null : _confirm,
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: vibrantOrange,
                                    foregroundColor: Colors.white,
                                    disabledBackgroundColor: vibrantOrange
                                        .withValues(alpha: 0.5),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(26),
                                    ),
                                    elevation: 3,
                                  ),
                                  child: _isConfirming
                                      ? const SizedBox(
                                          width: 24,
                                          height: 24,
                                          child: CircularProgressIndicator(
                                            color: Colors.white,
                                            strokeWidth: 2.5,
                                          ),
                                        )
                                      : Text(
                                          'Confirm & Finish',
                                          style: GoogleFonts.poppins(
                                            fontSize: 16,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                ),
                              ),
                            ],
                          ],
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

// ── Simple label/value data class ─────────────────────────────────────────────

class _SummaryRow {
  final String label;
  final String? value;
  const _SummaryRow(this.label, this.value);
}
