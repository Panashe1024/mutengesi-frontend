import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:country_picker/country_picker.dart';

import '../../constants/colors.dart';
import '../../services/auth_service.dart';
import '../../constants/dialog.dart';
import '../../widgets/auth_footer.dart';
import '../../widgets/app_texture_overlay.dart';
import '../../widgets/country_flag_image.dart';
import '../../widgets/onboarding_card_back_button.dart';
import '../../widgets/onboarding_header_line.dart';
import '../../widgets/step_indicator.dart';
import '../../utils/local_phone_input_formatter.dart';
import 'business_details_screen.dart';

class PersonalDetailsScreen extends StatefulWidget {
  final String email;
  final Map<String, dynamic>? initialData;
  final int maxEnabledStep;
  final Map<String, dynamic>? businessDataForSave;
  final List<Map<String, dynamic>>? branchesDataForSave;

  const PersonalDetailsScreen({
    super.key,
    required this.email,
    this.initialData,
    this.maxEnabledStep = 3,
    this.businessDataForSave,
    this.branchesDataForSave,
  });

  @override
  State<PersonalDetailsScreen> createState() => _PersonalDetailsScreenState();
}

class _PersonalDetailsScreenState extends State<PersonalDetailsScreen>
    with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final _firstNameKey = GlobalKey();
  final _lastNameKey = GlobalKey();
  final _phone1Key = GlobalKey();
  final _phone2Key = GlobalKey();
  final _firstNameController = TextEditingController();
  final _lastNameController = TextEditingController();
  final _phoneNumberController = TextEditingController();
  final _phone2Controller = TextEditingController();
  final _firstNameFocusNode = FocusNode();
  final _lastNameFocusNode = FocusNode();
  final _phone1FocusNode = FocusNode();
  final _phone2FocusNode = FocusNode();

  late Country _selectedCountry;
  late Country _selectedCountry2;

  String? _fullPhoneNumber;
  String? _fullPhoneNumber2;
  bool _isLoading = false;

  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;

  @override
  void initState() {
    super.initState();

    _selectedCountry = CountryService().findByCode('ZW')!;
    _selectedCountry2 = CountryService().findByCode('ZW')!;

    // Prefill if initialData exists
    if (widget.initialData != null) {
      _firstNameController.text = widget.initialData!['first_name'] ?? '';
      _lastNameController.text = widget.initialData!['last_name'] ?? '';
      final phone1 = widget.initialData!['phone1'] ?? '';
      final phone2 = widget.initialData!['phone2'] ?? '';

      if (phone1.isNotEmpty) {
        _parseAndSetPhone(phone1, isPrimary: true);
      }
      if (phone2.isNotEmpty) {
        _parseAndSetPhone(phone2, isPrimary: false);
      }
    }

    _firstNameController.addListener(() {
      _normalizeController(
        _firstNameController,
        (value) => value.replaceAll(RegExp(r'\s+'), ''),
      );
    });
    _lastNameController.addListener(() {
      _normalizeController(
        _lastNameController,
        (value) => value.replaceAll(RegExp(r'\s+'), ''),
      );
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
    _firstNameFocusNode.dispose();
    _lastNameFocusNode.dispose();
    _phone1FocusNode.dispose();
    _phone2FocusNode.dispose();
    _firstNameController.dispose();
    _lastNameController.dispose();
    _phoneNumberController.dispose();
    _phone2Controller.dispose();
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
    final firstName = _firstNameController.text.trim();
    if (firstName.isEmpty || firstName.contains(' ')) {
      await _scrollToField(_firstNameKey, focusNode: _firstNameFocusNode);
      return;
    }

    final lastName = _lastNameController.text.trim();
    if (lastName.isEmpty || lastName.contains(' ')) {
      await _scrollToField(_lastNameKey, focusNode: _lastNameFocusNode);
      return;
    }

    final phone1 = _phoneNumberController.text.trim();
    if (phone1.isEmpty ||
        !RegExp(r'^[0-9]+$').hasMatch(phone1) ||
        phone1.startsWith('0') ||
        phone1.length < 7 ||
        phone1.length > 12) {
      await _scrollToField(_phone1Key, focusNode: _phone1FocusNode);
      return;
    }

    final phone2 = _phone2Controller.text.trim();
    if (phone2.isNotEmpty &&
        (!RegExp(r'^[0-9]+$').hasMatch(phone2) ||
            phone2.startsWith('0') ||
            phone2.length < 7 ||
            phone2.length > 12)) {
      await _scrollToField(_phone2Key, focusNode: _phone2FocusNode);
    }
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

  void _updateFullPhoneNumber() {
    final localNumber = _phoneNumberController.text.trim();
    if (localNumber.isEmpty) {
      _fullPhoneNumber = null;
      return;
    }
    _fullPhoneNumber = '+${_selectedCountry.phoneCode}$localNumber';
  }

  void _updateFullPhoneNumber2() {
    final localNumber = _phone2Controller.text.trim();
    if (localNumber.isEmpty) {
      _fullPhoneNumber2 = null;
      return;
    }
    _fullPhoneNumber2 = '+${_selectedCountry2.phoneCode}$localNumber';
  }

  void _parseAndSetPhone(String phone, {required bool isPrimary}) {
    final allCountries = CountryService().getAll();
    if (!phone.startsWith('+')) {
      if (isPrimary) {
        _phoneNumberController.text = phone;
      } else {
        _phone2Controller.text = phone;
      }
      return;
    }

    final digits = phone.substring(1);
    final sortedCountries = List<Country>.from(allCountries)
      ..sort((a, b) => b.phoneCode.length.compareTo(a.phoneCode.length));

    for (final country in sortedCountries) {
      if (digits.startsWith(country.phoneCode)) {
        final localNumber = digits.substring(country.phoneCode.length);
        if (isPrimary) {
          _selectedCountry = country;
          _phoneNumberController.text = localNumber;
        } else {
          _selectedCountry2 = country;
          _phone2Controller.text = localNumber;
        }
        return;
      }
    }

    if (isPrimary) {
      _phoneNumberController.text = phone;
    } else {
      _phone2Controller.text = phone;
    }
  }

  Future<void> _showCompactCountryPicker({
    required Country selectedCountry,
    required ValueChanged<Country> onSelected,
  }) async {
    final allCountries = CountryService().getAll();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        final searchController = TextEditingController();
        List<Country> filteredCountries = List<Country>.from(allCountries);

        return StatefulBuilder(
          builder: (context, setModalState) {
            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(context).viewInsets.bottom + 12,
                left: 16,
                right: 16,
                top: 16,
              ),
              child: Center(
                child: Material(
                  color: Colors.transparent,
                  child: Container(
                    width: 180,
                    constraints: BoxConstraints(
                      maxHeight: MediaQuery.of(context).size.height * 0.45,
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
                                      country.phoneCode.contains(query);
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
                            itemBuilder: (context, index) {
                              final country = filteredCountries[index];
                              final isSelected =
                                  country.countryCode ==
                                  selectedCountry.countryCode;

                              return InkWell(
                                borderRadius: BorderRadius.circular(10),
                                onTap: () {
                                  onSelected(country);
                                  Navigator.pop(context);
                                },
                                child: Container(
                                  height: 34,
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
                                        width: 22,
                                        height: 16,
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          '+${country.phoneCode}',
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
  }

  Widget _buildPhoneField({
    GlobalKey? fieldKey,
    required Country selectedCountry,
    required TextEditingController controller,
    FocusNode? focusNode,
    required String hintText,
    required VoidCallback onCountryTap,
    required VoidCallback onChanged,
    bool isRequired = true,
  }) {
    return TextFormField(
      key: fieldKey,
      controller: controller,
      focusNode: focusNode,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      keyboardType: const TextInputType.numberWithOptions(decimal: false),
      style: GoogleFonts.poppins(
        fontSize: 14,
        fontWeight: FontWeight.w500,
        color: Colors.black87,
      ),
      decoration: InputDecoration(
        hintText: hintText,
        hintStyle: GoogleFonts.poppins(
          color: Colors.grey.shade400,
          fontSize: 13,
        ),
        filled: true,
        fillColor: Colors.white,
        prefixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 0),
        prefixIcon: Padding(
          padding: const EdgeInsets.only(left: 6, right: 8),
          child: GestureDetector(
            onTap: onCountryTap,
            child: Container(
              margin: const EdgeInsets.symmetric(vertical: 4),
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                color: Colors.grey.shade50,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CountryFlagImage(
                    countryCode: selectedCountry.countryCode,
                    width: 24,
                    height: 18,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '+${selectedCountry.phoneCode}',
                    style: GoogleFonts.poppins(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: deepPurple,
                    ),
                  ),
                  const SizedBox(width: 2),
                  const Icon(
                    Icons.keyboard_arrow_down_rounded,
                    size: 18,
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

        if (!isRequired && text.isEmpty) return null;

        if (text.isEmpty) {
          return 'Phone number is required';
        }
        if (!RegExp(r'^[0-9]+$').hasMatch(text)) {
          return 'Only digits allowed';
        }
        if (text.startsWith('0')) {
          return 'Phone number cannot start with 0';
        }
        if (text.length < 7) {
          return 'Phone number must be at least 7 digits';
        }
        if (text.length > 12) {
          return 'Phone number can be at most 12 digits';
        }
        return null;
      },
      inputFormatters: [
        const LocalPhoneInputFormatter(maxLength: 12),
      ],
      onChanged: (_) => onChanged(),
    );
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) {
      await _focusFirstInvalidField();
      return;
    }

    _updateFullPhoneNumber();
    _updateFullPhoneNumber2();

    if (_fullPhoneNumber == null || _fullPhoneNumber!.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Enter 7 to 12 digits and do not start with 0'),
        ),
      );
      return;
    }

    setState(() => _isLoading = true);

    final result = await AuthService().savePersonalDetails(
      firstName: _firstNameController.text.trim(),
      lastName: _lastNameController.text.trim(),
      phone1: _fullPhoneNumber!,
      phone2: _fullPhoneNumber2, // may be null
    );

    setState(() => _isLoading = false);

    if (!mounted) return;

    if (result['success']) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (context) => BusinessDetailsScreen(
            email: widget.email,
            initialData: widget.businessDataForSave,
            branchesDataForSave: widget.branchesDataForSave,
            maxEnabledStep: math.max(widget.maxEnabledStep, 4),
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
                      Positioned(
                        top: 8,
                        left: 0,
                        right: 0,
                        child: StepIndicator(
                          currentStep: 3,
                          email: widget.email,
                          allowNavigation: true,
                          maxEnabledStep: widget.maxEnabledStep,
                          personalDataOverride: widget.initialData,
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
                                              Icons.person_outline,
                                              color: Colors.white,
                                              size: 28,
                                            ),
                                          ),
                                        ),
                                        Positioned(
                                          top: 0,
                                          left: 0,
                                          child: OnboardingCardBackButton(
                                            onPressed: () => Navigator.pop(context),
                                            compact: !isDesktop,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Personal Details',
                                    style: GoogleFonts.pacifico(
                                      fontSize: 24,
                                      color: deepPurple,
                                    ),
                                  ),
                                  const SizedBox(height: 18),
                                  Form(
                                    key: _formKey,
                                    child: Column(
                                      children: [
                                        // First Name
                                        TextFormField(
                                          key: _firstNameKey,
                                          controller: _firstNameController,
                                          focusNode: _firstNameFocusNode,
                                          inputFormatters: [
                                            FilteringTextInputFormatter.allow(
                                              RegExp(r"[A-Za-z'-]"),
                                            ),
                                          ],
                                          decoration: InputDecoration(
                                            labelText: 'First Name',
                                            labelStyle: TextStyle(
                                              color: deepPurple.withValues(
                                                alpha: 0.7,
                                              ),
                                            ),
                                            prefixIcon: Icon(
                                              Icons.person,
                                              color: vibrantOrange,
                                            ),
                                            filled: true,
                                            fillColor: Colors.white,
                                            border: OutlineInputBorder(
                                              borderRadius:
                                                  BorderRadius.circular(15),
                                              borderSide: BorderSide.none,
                                            ),
                                            focusedBorder: OutlineInputBorder(
                                              borderRadius:
                                                  BorderRadius.circular(15),
                                              borderSide: BorderSide(
                                                color: vibrantOrange,
                                                width: 2,
                                              ),
                                            ),
                                          ),
                                          validator: (value) {
                                            if (value == null ||
                                                value.trim().isEmpty) {
                                              return 'First name is required';
                                            }
                                            if (value.contains(' ')) {
                                              return 'Spaces are not allowed';
                                            }
                                            return null;
                                          },
                                        ),
                                        const SizedBox(height: 16),

                                        // Last Name
                                        TextFormField(
                                          key: _lastNameKey,
                                          controller: _lastNameController,
                                          focusNode: _lastNameFocusNode,
                                          inputFormatters: [
                                            FilteringTextInputFormatter.allow(
                                              RegExp(r"[A-Za-z'-]"),
                                            ),
                                          ],
                                          decoration: InputDecoration(
                                            labelText: 'Last Name',
                                            labelStyle: TextStyle(
                                              color: deepPurple.withValues(
                                                alpha: 0.7,
                                              ),
                                            ),
                                            prefixIcon: Icon(
                                              Icons.person,
                                              color: vibrantOrange,
                                            ),
                                            filled: true,
                                            fillColor: Colors.white,
                                            border: OutlineInputBorder(
                                              borderRadius:
                                                  BorderRadius.circular(15),
                                              borderSide: BorderSide.none,
                                            ),
                                            focusedBorder: OutlineInputBorder(
                                              borderRadius:
                                                  BorderRadius.circular(15),
                                              borderSide: BorderSide(
                                                color: vibrantOrange,
                                                width: 2,
                                              ),
                                            ),
                                          ),
                                          validator: (value) {
                                            if (value == null ||
                                                value.trim().isEmpty) {
                                              return 'Last name is required';
                                            }
                                            if (value.contains(' ')) {
                                              return 'Spaces are not allowed';
                                            }
                                            return null;
                                          },
                                        ),
                                        const SizedBox(height: 16),

                                        // Phone Number
                                        Align(
                                          alignment: Alignment.centerLeft,
                                          child: Text(
                                            'Phone Number',
                                            style: GoogleFonts.poppins(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w500,
                                              color: deepPurple.withValues(
                                                alpha: 0.75,
                                              ),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 8),
                                        _buildPhoneField(
                                          fieldKey: _phone1Key,
                                          selectedCountry: _selectedCountry,
                                          controller: _phoneNumberController,
                                          focusNode: _phone1FocusNode,
                                          hintText: 'Phone number',
                                          onCountryTap: () =>
                                              _showCompactCountryPicker(
                                                selectedCountry:
                                                    _selectedCountry,
                                                onSelected: (country) {
                                                  setState(() {
                                                    _selectedCountry = country;
                                                    _updateFullPhoneNumber();
                                                  });
                                                },
                                              ),
                                          onChanged: _updateFullPhoneNumber,
                                        ),
                                        const SizedBox(height: 16),

                                        // Secondary Phone (optional)
                                        Align(
                                          alignment: Alignment.centerLeft,
                                          child: Text(
                                            'Secondary Phone (optional)',
                                            style: GoogleFonts.poppins(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w500,
                                              color: deepPurple.withValues(
                                                alpha: 0.75,
                                              ),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 8),
                                        _buildPhoneField(
                                          fieldKey: _phone2Key,
                                          selectedCountry: _selectedCountry2,
                                          controller: _phone2Controller,
                                          focusNode: _phone2FocusNode,
                                          hintText: 'Secondary phone',
                                          isRequired: false,
                                          onCountryTap: () =>
                                              _showCompactCountryPicker(
                                                selectedCountry:
                                                    _selectedCountry2,
                                                onSelected: (country) {
                                                  setState(() {
                                                    _selectedCountry2 = country;
                                                    _updateFullPhoneNumber2();
                                                  });
                                                },
                                              ),
                                          onChanged: _updateFullPhoneNumber2,
                                        ),
                                        const SizedBox(height: 30),

                                        // Submit button
                                        SizedBox(
                                          width: double.infinity,
                                          height: 50,
                                          child: ElevatedButton(
                                            onPressed: _isLoading
                                                ? null
                                                : _submit,
                                            style: ElevatedButton.styleFrom(
                                              backgroundColor: vibrantOrange,
                                              foregroundColor: Colors.white,
                                              shape: RoundedRectangleBorder(
                                                borderRadius:
                                                    BorderRadius.circular(25),
                                              ),
                                              elevation: 3,
                                            ),
                                            child: _isLoading
                                                ? const CircularProgressIndicator(
                                                    color: Colors.white,
                                                  )
                                                : Text(
                                                    'Continue',
                                                    style: GoogleFonts.poppins(
                                                      fontSize: 16,
                                                      fontWeight:
                                                          FontWeight.bold,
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
