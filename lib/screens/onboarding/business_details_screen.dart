import 'dart:math' as math;

import 'package:country_picker/country_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../constants/colors.dart';
import '../../constants/dialog.dart';
import '../../services/auth_service.dart';
import '../../widgets/auth_footer.dart';
import '../../widgets/app_texture_overlay.dart';
import '../../widgets/country_flag_image.dart';
import '../../widgets/onboarding_card_back_button.dart';
import '../../widgets/onboarding_header_line.dart';
import '../../widgets/step_indicator.dart';
import '../../utils/local_phone_input_formatter.dart';
import '../../utils/website_utils.dart';
import 'branch_details_screen.dart';

class BusinessDetailsScreen extends StatefulWidget {
  final String email;
  final Map<String, dynamic>? initialData;
  final int maxEnabledStep;
  final List<Map<String, dynamic>>? branchesDataForSave;

  const BusinessDetailsScreen({
    super.key,
    required this.email,
    this.initialData,
    this.maxEnabledStep = 4,
    this.branchesDataForSave,
  });

  @override
  State<BusinessDetailsScreen> createState() => _BusinessDetailsScreenState();
}

class _BusinessDetailsScreenState extends State<BusinessDetailsScreen>
    with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final _businessNameKey = GlobalKey();
  final _emailKey = GlobalKey();
  final _phoneKey = GlobalKey();
  final _websiteKey = GlobalKey();
  final _countryKey = GlobalKey();
  final _businessNameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _websiteController = TextEditingController();
  final _businessNameFocusNode = FocusNode();
  final _emailFocusNode = FocusNode();
  final _phoneFocusNode = FocusNode();
  final _websiteFocusNode = FocusNode();

  late Country _selectedBusinessCountry;
  late Country _selectedPhoneCountry;
  String? _fullPhoneNumber;
  bool _isLoading = false;

  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;

  @override
  void initState() {
    super.initState();

    final allCountries = CountryService().getAll();
    final defaultCountry =
        CountryService().findByCode('ZW') ?? allCountries.first;
    _selectedBusinessCountry = defaultCountry;
    _selectedPhoneCountry = defaultCountry;

    final data = widget.initialData;
    if (data != null) {
      _businessNameController.text =
          _pickString(data, ['business_name', 'name']) ?? '';
      _emailController.text = _pickString(data, ['email']) ?? '';
      _websiteController.text = _pickString(data, ['website']) ?? '';

      final countryName = _pickString(data, ['country']);
      if (countryName != null) {
        final matchedCountry = allCountries.where(
          (country) => country.name.toLowerCase() == countryName.toLowerCase(),
        );
        if (matchedCountry.isNotEmpty) {
          _selectedBusinessCountry = matchedCountry.first;
        }
      }

      final phone = _pickString(data, ['phone']);
      if (phone != null && phone.isNotEmpty) {
        _parseAndSetPhone(phone, allCountries);
      }
    }

    _emailController.addListener(() {
      _normalizeController(_emailController, _normalizeEmailValue);
    });
    _websiteController.addListener(() {
      _normalizeController(_websiteController, _normalizeWebsiteValue);
    });

    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeIn),
    );
    _slideAnimation =
        Tween<Offset>(begin: const Offset(0, 0.1), end: Offset.zero).animate(
          CurvedAnimation(parent: _animationController, curve: Curves.easeOut),
        );
    _animationController.forward();
  }

  @override
  void dispose() {
    _businessNameFocusNode.dispose();
    _emailFocusNode.dispose();
    _phoneFocusNode.dispose();
    _websiteFocusNode.dispose();
    _businessNameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _websiteController.dispose();
    _animationController.dispose();
    super.dispose();
  }

  Future<void> _scrollToField(
    GlobalKey key, {
    FocusNode? focusNode,
  }) async {
    focusNode?.requestFocus();
    await Future.delayed(const Duration(milliseconds: 50));
    final fieldContext = key.currentContext;
    if (fieldContext != null && fieldContext.mounted) {
      await Scrollable.ensureVisible(
        fieldContext,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
        alignment: 0.2,
      );
    }
  }

  Future<void> _focusFirstInvalidField() async {
    final businessName = _businessNameController.text.trim();
    if (businessName.isEmpty) {
      await _scrollToField(
        _businessNameKey,
        focusNode: _businessNameFocusNode,
      );
      return;
    }

    final email = _normalizeEmailValue(_emailController.text.trim());
    if (email.isNotEmpty &&
        !RegExp(r'^[^@]+@[^@]+\.[^@]+$').hasMatch(email)) {
      await _scrollToField(_emailKey, focusNode: _emailFocusNode);
      return;
    }

    final phone = _phoneController.text.trim();
    if (phone.isNotEmpty &&
        (!RegExp(r'^[0-9]+$').hasMatch(phone) ||
            phone.startsWith('0') ||
            phone.length < 7 ||
            phone.length > 12)) {
      await _scrollToField(_phoneKey, focusNode: _phoneFocusNode);
      return;
    }

    final websiteError = _validateWebsite(_websiteController.text);
    if (websiteError != null) {
      await _scrollToField(_websiteKey, focusNode: _websiteFocusNode);
      return;
    }

    await _scrollToField(_countryKey);
  }

  void _normalizeController(
    TextEditingController controller,
    String Function(String value) transform,
  ) {
    final updated = transform(controller.text);
    if (updated == controller.text) {
      return;
    }
    controller.value = controller.value.copyWith(
      text: updated,
      selection: TextSelection.collapsed(offset: updated.length),
      composing: TextRange.empty,
    );
  }

  String _normalizeEmailValue(String value) {
    return value.toLowerCase().replaceAll(RegExp(r'\s+'), '');
  }

  String _normalizeWebsiteValue(String value) {
    return normalizeWebsiteValue(value);
  }

  String? _validateEmail(String? value) {
    final text = _normalizeEmailValue(value ?? '');
    if (text.isEmpty) return null;
    if (!RegExp(r'^[^@]+@[^@]+\.[^@]+$').hasMatch(text)) {
      return 'Enter a valid email';
    }
    return null;
  }

  String? _validateWebsite(String? value) {
    final text = _normalizeWebsiteValue(value ?? '');
    if (text.isEmpty) return null;
    if (!isValidWebsiteValue(text)) {
      return 'Enter a valid website';
    }
    return null;
  }

  void _showBusinessInfoSheet() {
    showDialog<void>(
      context: context,
      builder: (context) {
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
          child: Container(
            constraints: const BoxConstraints(maxWidth: 420),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(28),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.12),
                  blurRadius: 28,
                  offset: const Offset(0, 14),
                ),
              ],
            ),
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: vibrantOrange.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.info_outline,
                        color: vibrantOrange,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Business vs Branch',
                        style: GoogleFonts.poppins(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: deepPurple,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close_rounded),
                      color: Colors.grey.shade500,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  'Business = the main company. Branch = one location under it.',
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    color: Colors.grey.shade700,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Example: Mutengesi Traders is the business. Harare CBD Shop is a branch.',
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    color: Colors.grey.shade700,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  String? _pickString(Map<String, dynamic> data, List<String> keys) {
    for (final key in keys) {
      final value = data[key];
      if (value == null) continue;
      final text = value.toString().trim();
      if (text.isNotEmpty) return text;
    }
    return null;
  }

  void _parseAndSetPhone(String phone, List<Country> allCountries) {
    if (!phone.startsWith('+')) {
      _phoneController.text = phone;
      return;
    }

    final digits = phone.substring(1);
    final sortedCountries = List<Country>.from(allCountries)
      ..sort((a, b) => b.phoneCode.length.compareTo(a.phoneCode.length));

    for (final country in sortedCountries) {
      if (digits.startsWith(country.phoneCode)) {
        _selectedPhoneCountry = country;
        _phoneController.text = digits.substring(country.phoneCode.length);
        _updateFullPhoneNumber();
        return;
      }
    }

    _phoneController.text = phone;
  }

  void _updateFullPhoneNumber() {
    final local = _phoneController.text.trim();
    _fullPhoneNumber = local.isEmpty
        ? null
        : '+${_selectedPhoneCountry.phoneCode}$local';
  }

  Future<Country?> _showCountryPickerSheet({
    required Country current,
    required bool showPhoneCode,
  }) async {
    final allCountries = CountryService().getAll();
    Country? selected;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final searchController = TextEditingController();
        List<Country> filteredCountries = List<Country>.from(allCountries);

        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 12,
                left: 16,
                right: 16,
                top: 16,
              ),
              child: Center(
                child: Material(
                  color: Colors.transparent,
                  child: Container(
                    width: showPhoneCode ? 220 : 240,
                    constraints: BoxConstraints(
                      maxHeight: MediaQuery.of(ctx).size.height * 0.5,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.14),
                          blurRadius: 24,
                          offset: const Offset(0, 10),
                        ),
                      ],
                    ),
                    child: Column(
                      children: [
                        const SizedBox(height: 10),
                        Container(
                          width: 32,
                          height: 4,
                          decoration: BoxDecoration(
                            color: Colors.grey.shade300,
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          child: TextField(
                            controller: searchController,
                            autofocus: true,
                            style: GoogleFonts.poppins(fontSize: 12),
                            onChanged: (value) {
                              final query = value.trim().toLowerCase();
                              setModalState(() {
                                filteredCountries = allCountries.where((
                                  country,
                                ) {
                                  return country.name.toLowerCase().contains(
                                        query,
                                      ) ||
                                      (showPhoneCode &&
                                          country.phoneCode.contains(query));
                                }).toList();
                              });
                            },
                            decoration: InputDecoration(
                              hintText: 'Search',
                              hintStyle: GoogleFonts.poppins(fontSize: 12),
                              prefixIcon: const Icon(Icons.search, size: 16),
                              isDense: true,
                              filled: true,
                              fillColor: Colors.grey.shade50,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 10,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide(
                                  color: Colors.grey.shade300,
                                ),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide(
                                  color: Colors.grey.shade300,
                                ),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide(
                                  color: vibrantOrange,
                                  width: 1.2,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Expanded(
                          child: ListView.separated(
                            padding: const EdgeInsets.fromLTRB(8, 0, 8, 10),
                            itemCount: filteredCountries.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 3),
                            itemBuilder: (ctx, index) {
                              final country = filteredCountries[index];
                              final isSelected =
                                  country.countryCode == current.countryCode;

                              return InkWell(
                                borderRadius: BorderRadius.circular(10),
                                onTap: () {
                                  selected = country;
                                  Navigator.pop(ctx);
                                },
                                child: Container(
                                  height: 38,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? vibrantOrange.withValues(alpha: 0.08)
                                        : Colors.white,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: isSelected
                                          ? vibrantOrange.withValues(
                                              alpha: 0.28,
                                            )
                                          : Colors.grey.shade200,
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      CountryFlagImage(
                                        countryCode: country.countryCode,
                                        width: 26,
                                        height: 18,
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          showPhoneCode
                                              ? '+${country.phoneCode}'
                                              : country.name,
                                          overflow: TextOverflow.ellipsis,
                                          style: GoogleFonts.poppins(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            color: deepPurple,
                                          ),
                                        ),
                                      ),
                                      if (isSelected)
                                        Icon(
                                          Icons.check_circle_rounded,
                                          color: vibrantOrange,
                                          size: 14,
                                        ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );

    return selected;
  }

  Widget _buildTextField({
    GlobalKey? fieldKey,
    required TextEditingController controller,
    FocusNode? focusNode,
    required String label,
    required IconData icon,
    TextInputType keyboardType = TextInputType.text,
    String? hint,
    String? Function(String?)? validator,
    List<TextInputFormatter>? inputFormatters,
  }) {
    return TextFormField(
      key: fieldKey,
      controller: controller,
      focusNode: focusNode,
      keyboardType: keyboardType,
      inputFormatters: inputFormatters,
      style: GoogleFonts.poppins(
        fontSize: 14,
        fontWeight: FontWeight.w500,
        color: Colors.black87,
      ),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: TextStyle(color: deepPurple.withValues(alpha: 0.7)),
        hintText: hint,
        hintStyle: GoogleFonts.poppins(
          color: Colors.grey.shade400,
          fontSize: 13,
        ),
        prefixIcon: Icon(icon, color: vibrantOrange),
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
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: BorderSide(color: errorRed, width: 1.2),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: BorderSide(color: errorRed, width: 1.6),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 14,
        ),
      ),
      validator: validator,
    );
  }

  Widget _buildCountrySelector() {
    return Container(
      key: _countryKey,
      child: InkWell(
      onTap: () async {
        final selected = await _showCountryPickerSheet(
          current: _selectedBusinessCountry,
          showPhoneCode: false,
        );
        if (selected != null) {
          setState(() => _selectedBusinessCountry = selected);
        }
      },
      borderRadius: BorderRadius.circular(15),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(15),
        ),
        child: Row(
          children: [
            const Icon(Icons.public, color: vibrantOrange),
            const SizedBox(width: 12),
            CountryFlagImage(
              countryCode: _selectedBusinessCountry.countryCode,
              width: 26,
              height: 18,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                _selectedBusinessCountry.name,
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: Colors.black87,
                ),
              ),
            ),
            const Icon(Icons.keyboard_arrow_down_rounded),
          ],
        ),
      ),
      ),
    );
  }

  Widget _buildPhoneField() {
    return TextFormField(
      key: _phoneKey,
      controller: _phoneController,
      focusNode: _phoneFocusNode,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      keyboardType: const TextInputType.numberWithOptions(decimal: false),
      style: GoogleFonts.poppins(
        fontSize: 14,
        fontWeight: FontWeight.w500,
        color: Colors.black87,
      ),
      decoration: InputDecoration(
        labelText: 'Phone',
        labelStyle: TextStyle(color: deepPurple.withValues(alpha: 0.7)),
        hintText: '771234567',
        hintStyle: GoogleFonts.poppins(
          color: Colors.grey.shade400,
          fontSize: 13,
        ),
        filled: true,
        fillColor: Colors.white,
        prefixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 0),
        prefixIcon: Padding(
          padding: const EdgeInsets.only(left: 6, right: 4),
          child: GestureDetector(
            onTap: () async {
              final selected = await _showCountryPickerSheet(
                current: _selectedPhoneCountry,
                showPhoneCode: true,
              );
              if (selected != null) {
                setState(() {
                  _selectedPhoneCountry = selected;
                  _updateFullPhoneNumber();
                });
              }
            },
            child: Container(
              margin: const EdgeInsets.symmetric(vertical: 6),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.grey.shade50,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CountryFlagImage(
                    countryCode: _selectedPhoneCountry.countryCode,
                    width: 26,
                    height: 18,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '+${_selectedPhoneCountry.phoneCode}',
                    style: GoogleFonts.poppins(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: deepPurple,
                    ),
                  ),
                  const SizedBox(width: 2),
                  const Icon(
                    Icons.keyboard_arrow_down_rounded,
                    size: 16,
                    color: Colors.black54,
                  ),
                ],
              ),
            ),
          ),
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: BorderSide(color: vibrantOrange, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: BorderSide(color: errorRed, width: 1.2),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: BorderSide(color: errorRed, width: 1.6),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 14,
        ),
      ),
      validator: (value) {
        final text = value?.trim() ?? '';
        if (text.isEmpty) return null;
        if (!RegExp(r'^[0-9]+$').hasMatch(text)) return 'Only digits allowed';
        if (text.startsWith('0')) return 'Phone number cannot start with 0';
        if (text.length < 7) return 'Phone number must be at least 7 digits';
        if (text.length > 12) return 'Phone number can be at most 12 digits';
        return null;
      },
      inputFormatters: [
        const LocalPhoneInputFormatter(maxLength: 12),
      ],
      onChanged: (_) => _updateFullPhoneNumber(),
    );
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) {
      await _focusFirstInvalidField();
      return;
    }

    _updateFullPhoneNumber();
    setState(() => _isLoading = true);

    final result = await AuthService().saveBusinessDetails(
      businessName: _businessNameController.text.trim(),
      ownerEmail: widget.email,
      email: _emailController.text.trim().isEmpty
          ? null
          : _normalizeEmailValue(_emailController.text.trim()),
      phone: _fullPhoneNumber,
      website: _websiteController.text.trim().isEmpty
          ? null
          : _normalizeWebsiteValue(_websiteController.text.trim()),
      country: _selectedBusinessCountry.name,
    );

    setState(() => _isLoading = false);
    if (!mounted) return;

    if (result['success'] == true) {
      final businessForSave = <String, dynamic>{
        'name': _businessNameController.text.trim(),
        'business_name': _businessNameController.text.trim(),
        'owner_email': widget.email,
        'country': _selectedBusinessCountry.name,
        if (_emailController.text.trim().isNotEmpty)
          'email': _normalizeEmailValue(_emailController.text.trim()),
        if (_fullPhoneNumber != null) 'phone': _fullPhoneNumber,
        if (_websiteController.text.trim().isNotEmpty)
          'website': _normalizeWebsiteValue(_websiteController.text.trim()),
      };
      if (!mounted) return;

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => BranchDetailsScreen(
            email: widget.email,
            initialData: widget.branchesDataForSave?.isNotEmpty == true
                ? widget.branchesDataForSave!.first
                : null,
            businessDataForSave: businessForSave,
            maxEnabledStep: math.max(widget.maxEnabledStep, 5),
          ),
        ),
      );
    } else {
      SuccessDialog.showCenteredDialog(
        context: context,
        title: 'Failed to save',
        message: result['message']?.toString() ?? '',
        icon: Icons.error_outline,
        iconColor: errorRed,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final isDesktop = size.width > 800;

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
          const Positioned.fill(child: AppTextureOverlay()),
          SafeArea(
            bottom: false,
            child: Column(
              children: [
                SizedBox(
                  height: 68,
                  child: Stack(
                    children: [
                      Positioned(
                        top: 8,
                        left: 0,
                        right: 0,
                        child: StepIndicator(
                          currentStep: 4,
                          email: widget.email,
                          allowNavigation: true,
                          maxEnabledStep: widget.maxEnabledStep,
                          businessDataOverride: widget.initialData,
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
                        constraints: const BoxConstraints(maxWidth: 500),
                        child: FadeTransition(
                          opacity: _fadeAnimation,
                          child: SlideTransition(
                            position: _slideAnimation,
                            child: Container(
                              padding: EdgeInsets.fromLTRB(
                                isDesktop ? 40 : 24,
                                isDesktop ? 22 : 16,
                                isDesktop ? 40 : 24,
                                isDesktop ? 40 : 24,
                              ),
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
                              child: Form(
                                key: _formKey,
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    SizedBox(
                                      width: double.infinity,
                                      height: 72,
                                      child: Stack(
                                        alignment: Alignment.topCenter,
                                        children: [
                                          Align(
                                            alignment: Alignment.topCenter,
                                            child: Container(
                                              padding: const EdgeInsets.all(12),
                                              decoration: BoxDecoration(
                                                gradient: LinearGradient(
                                                  colors: [
                                                    vibrantOrange,
                                                    deepPurple,
                                                  ],
                                                ),
                                                shape: BoxShape.circle,
                                              ),
                                              child: const Icon(
                                                Icons.business_center,
                                                color: Colors.white,
                                                size: 28,
                                              ),
                                            ),
                                          ),
                                          Positioned(
                                            top: 0,
                                            left: 0,
                                            child: OnboardingCardBackButton(
                                              onPressed: () =>
                                                  Navigator.pop(context),
                                              compact: !isDesktop,
                                            ),
                                          ),
                                          Positioned(
                                            top: 0,
                                            right: 0,
                                            child: IconButton(
                                              onPressed: _showBusinessInfoSheet,
                                              tooltip: 'Business help',
                                              icon: Icon(
                                                Icons.info_outline,
                                                color: deepPurple.withValues(
                                                  alpha: 0.72,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Center(
                                      child: Text(
                                        'Business Details',
                                        style: GoogleFonts.pacifico(
                                          fontSize: 24,
                                          color: deepPurple,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 18),
                                    _buildTextField(
                                      fieldKey: _businessNameKey,
                                      controller: _businessNameController,
                                      focusNode: _businessNameFocusNode,
                                      label: 'Business Name',
                                      icon: Icons.business,
                                      hint: 'e.g. Mutengesi Traders',
                                      validator: (value) {
                                        if (value == null ||
                                            value.trim().isEmpty) {
                                          return 'Business name is required';
                                        }
                                        return null;
                                      },
                                    ),
                                    const SizedBox(height: 16),
                                    _buildTextField(
                                      fieldKey: _emailKey,
                                      controller: _emailController,
                                      focusNode: _emailFocusNode,
                                      label: 'Business Email',
                                      icon: Icons.email_outlined,
                                      keyboardType: TextInputType.emailAddress,
                                      hint: 'contact@business.com',
                                      inputFormatters: [
                                        FilteringTextInputFormatter.deny(
                                          RegExp(r'\s'),
                                        ),
                                      ],
                                      validator: _validateEmail,
                                    ),
                                    const SizedBox(height: 16),
                                    _buildPhoneField(),
                                    const SizedBox(height: 16),
                                    _buildTextField(
                                      fieldKey: _websiteKey,
                                      controller: _websiteController,
                                      focusNode: _websiteFocusNode,
                                      label: 'Website',
                                      icon: Icons.language_outlined,
                                      keyboardType: TextInputType.url,
                                      hint: 'econet.com or https://econet.com',
                                      inputFormatters: [
                                        FilteringTextInputFormatter.deny(
                                          RegExp(r'\s'),
                                        ),
                                      ],
                                      validator: _validateWebsite,
                                    ),
                                    const SizedBox(height: 16),
                                    Text(
                                      'Country',
                                      style: GoogleFonts.poppins(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w500,
                                        color: deepPurple.withValues(
                                          alpha: 0.75,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    _buildCountrySelector(),
                                    const SizedBox(height: 32),
                                    SizedBox(
                                      width: double.infinity,
                                      height: 52,
                                      child: ElevatedButton(
                                        onPressed: _isLoading ? null : _submit,
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: vibrantOrange,
                                          foregroundColor: Colors.white,
                                          disabledBackgroundColor: vibrantOrange
                                              .withValues(alpha: 0.5),
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(
                                              26,
                                            ),
                                          ),
                                          elevation: 3,
                                        ),
                                        child: _isLoading
                                            ? const SizedBox(
                                                width: 24,
                                                height: 24,
                                                child:
                                                    CircularProgressIndicator(
                                                      color: Colors.white,
                                                      strokeWidth: 2.5,
                                                    ),
                                              )
                                            : Text(
                                                'Continue',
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
