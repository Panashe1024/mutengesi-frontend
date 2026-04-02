import 'package:country_picker/country_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../constants/colors.dart';
import '../../constants/dialog.dart';
import '../../services/auth_service.dart';
import '../../services/location_service.dart';
import '../../widgets/auth_footer.dart';
import '../../widgets/app_texture_overlay.dart';
import '../../widgets/country_flag_image.dart';
import '../../widgets/onboarding_card_back_button.dart';
import '../../widgets/onboarding_header_line.dart';
import '../../widgets/step_indicator.dart';
import '../../utils/local_phone_input_formatter.dart';
import 'review_screen.dart';

class BranchDetailsScreen extends StatefulWidget {
  final String email;
  final String? businessReference;
  final Map<String, dynamic>? initialData;
  final Map<String, dynamic>? businessDataForSave;
  final int maxEnabledStep;

  const BranchDetailsScreen({
    super.key,
    required this.email,
    this.businessReference,
    this.initialData,
    this.businessDataForSave,
    this.maxEnabledStep = 5,
  });

  @override
  State<BranchDetailsScreen> createState() => _BranchDetailsScreenState();
}

class _BranchDetailsScreenState extends State<BranchDetailsScreen>
    with SingleTickerProviderStateMixin {
  final _locationService = const LocationService();
  final _formKey = GlobalKey<FormState>();
  final _branchNameKey = GlobalKey();
  final _branchTypeKey = GlobalKey();
  final _employeesKey = GlobalKey();
  final _countryKey = GlobalKey();
  final _cityKey = GlobalKey();
  final _suburbKey = GlobalKey();
  final _addressKey = GlobalKey();
  final _phoneKey = GlobalKey();
  final _emailKey = GlobalKey();
  final _branchNameController = TextEditingController();
  final _numberOfEmployeesController = TextEditingController();
  final _addressController = TextEditingController();
  final _suburbController = TextEditingController();
  final _phoneNumberController = TextEditingController();
  final _emailAddressController = TextEditingController();
  final _branchNameFocusNode = FocusNode();
  final _employeesFocusNode = FocusNode();
  final _suburbFocusNode = FocusNode();
  final _addressFocusNode = FocusNode();
  final _phoneFocusNode = FocusNode();
  final _emailFocusNode = FocusNode();

  String? _selectedBranchType;
  final _branchTypes = ['Retail', 'Warehouse', 'Office'];
  late Country _selectedLocationCountry;
  late Country _selectedPhoneCountry;
  String? _selectedCity;
  String? _cityLoadError;
  List<String> _countryCities = const [];
  String? _fullPhoneNumber;
  bool _isLoading = false;
  bool _isLoadingCities = false;
  int _cityRequestId = 0;

  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;

  @override
  void initState() {
    super.initState();
    final allCountries = CountryService().getAll();
    final zw = CountryService().findByCode('ZW') ?? allCountries.first;
    _selectedPhoneCountry = zw;
    _selectedLocationCountry = zw;

    final d = widget.initialData;
    if (d != null) {
      _branchNameController.text =
          _pickString(d, ['branch_name', 'name']) ?? '';
      _selectedBranchType = _pickString(d, ['branch_type']);
      final employees = d['number_of_employees'] ?? d['numberOfEmployees'];
      if (employees != null) {
        _numberOfEmployeesController.text = employees.toString();
      }
      _addressController.text = _pickString(d, ['address']) ?? '';
      _suburbController.text = _pickString(d, ['suburb']) ?? '';
      _emailAddressController.text =
          _pickString(d, ['email_address', 'email']) ?? '';

      final countryName = _pickString(d, ['country']);
      if (countryName != null) {
        final match = allCountries.where(
          (country) => country.name.toLowerCase() == countryName.toLowerCase(),
        );
        if (match.isNotEmpty) {
          _selectedLocationCountry = match.first;
        }
      }

      final city = _pickString(d, ['city']);
      if (city != null) {
        _selectedCity = city;
      }

      final phone = _pickString(d, ['phone_number', 'phone']);
      if (phone != null && phone.isNotEmpty) {
        _parseAndSetPhone(phone, allCountries);
      }
    }

    _emailAddressController.addListener(() {
      _normalizeController(
        _emailAddressController,
        (value) => value.toLowerCase().replaceAll(RegExp(r'\s+'), ''),
      );
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadCitiesForCountry(keepCurrentCity: true);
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
    _branchNameFocusNode.dispose();
    _employeesFocusNode.dispose();
    _suburbFocusNode.dispose();
    _addressFocusNode.dispose();
    _phoneFocusNode.dispose();
    _emailFocusNode.dispose();
    _branchNameController.dispose();
    _numberOfEmployeesController.dispose();
    _addressController.dispose();
    _suburbController.dispose();
    _phoneNumberController.dispose();
    _emailAddressController.dispose();
    _animationController.dispose();
    super.dispose();
  }

  Future<void> _scrollToField(
    GlobalKey key, {
    FocusNode? focusNode,
  }) async {
    focusNode?.requestFocus();
    await Future.delayed(const Duration(milliseconds: 50));
    final context = key.currentContext;
    if (context != null) {
      await Scrollable.ensureVisible(
        context,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
        alignment: 0.2,
      );
    }
  }

  Future<void> _focusFirstInvalidField() async {
    final branchName = _branchNameController.text.trim();
    if (branchName.isEmpty) {
      await _scrollToField(_branchNameKey, focusNode: _branchNameFocusNode);
      return;
    }
    if (_selectedBranchType == null) {
      await _scrollToField(_branchTypeKey);
      return;
    }
    final employeesText = _numberOfEmployeesController.text.trim();
    if (employeesText.isEmpty || int.tryParse(employeesText) == null) {
      await _scrollToField(_employeesKey, focusNode: _employeesFocusNode);
      return;
    }
    if (_selectedLocationCountry.name.trim().isEmpty) {
      await _scrollToField(_countryKey);
      return;
    }
    final city = (_selectedCity ?? '').trim();
    if (_isLoadingCities && city.isEmpty) {
      await _scrollToField(_cityKey);
      return;
    }
    if (city.isEmpty) {
      await _scrollToField(_cityKey);
      return;
    }
    final suburb = _suburbController.text.trim();
    if (suburb.isEmpty) {
      await _scrollToField(_suburbKey, focusNode: _suburbFocusNode);
      return;
    }
    final address = _addressController.text.trim();
    if (address.isEmpty) {
      await _scrollToField(_addressKey, focusNode: _addressFocusNode);
      return;
    }
    final phone = _phoneNumberController.text.trim();
    if (phone.isNotEmpty &&
        (!RegExp(r'^[0-9]+$').hasMatch(phone) ||
            phone.startsWith('0') ||
            phone.length < 7 ||
            phone.length > 12)) {
      await _scrollToField(_phoneKey, focusNode: _phoneFocusNode);
      return;
    }
    final email = _emailAddressController.text.trim();
    if (email.isNotEmpty &&
        !RegExp(r'^[^@]+@[^@]+\.[^@]+$').hasMatch(email)) {
      await _scrollToField(_emailKey, focusNode: _emailFocusNode);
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

  void _showBranchInfoSheet() {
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
                        'What Is A Branch?',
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
                  'A branch is one physical location or outlet of your business.',
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    color: Colors.grey.shade700,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Example: Mutengesi Traders can have branches in Harare, Bulawayo, and Mutare.',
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
      _phoneNumberController.text = phone;
      return;
    }
    final digits = phone.substring(1);
    final sorted = List<Country>.from(allCountries)
      ..sort((a, b) => b.phoneCode.length.compareTo(a.phoneCode.length));
    for (final country in sorted) {
      if (digits.startsWith(country.phoneCode)) {
        _selectedPhoneCountry = country;
        _phoneNumberController.text = digits.substring(
          country.phoneCode.length,
        );
        _updateFullPhoneNumber();
        return;
      }
    }
    _phoneNumberController.text = phone;
  }

  void _updateFullPhoneNumber() {
    final local = _phoneNumberController.text.trim();
    _fullPhoneNumber = local.isEmpty
        ? null
        : '+${_selectedPhoneCountry.phoneCode}$local';
  }

  Future<void> _loadCitiesForCountry({bool keepCurrentCity = false}) async {
    final requestId = ++_cityRequestId;
    final currentCity = keepCurrentCity ? _selectedCity : null;

    setState(() {
      _isLoadingCities = true;
      _cityLoadError = null;
      _countryCities = const [];
      if (!keepCurrentCity) {
        _selectedCity = null;
      }
    });

    try {
      final cities = await _locationService.fetchCitiesByCountry(
        _selectedLocationCountry.name,
      );

      if (!mounted || requestId != _cityRequestId) return;

      setState(() {
        _countryCities = cities;
        _isLoadingCities = false;
        if (currentCity != null && cities.contains(currentCity)) {
          _selectedCity = currentCity;
        } else if (currentCity != null && currentCity.trim().isNotEmpty) {
          _selectedCity = currentCity;
        }
      });
    } on LocationServiceException catch (error) {
      if (!mounted || requestId != _cityRequestId) return;

      setState(() {
        _isLoadingCities = false;
        _countryCities = const [];
        _selectedCity = currentCity;
        _cityLoadError = error.message;
      });
    } catch (_) {
      if (!mounted || requestId != _cityRequestId) return;

      setState(() {
        _isLoadingCities = false;
        _countryCities = const [];
        _selectedCity = currentCity;
        _cityLoadError = 'Unable to load cities right now. Please try again.';
      });
    }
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
        final searchCtrl = TextEditingController();
        List<Country> filtered = List<Country>.from(allCountries);
        return StatefulBuilder(
          builder: (ctx, setModal) {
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
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const SizedBox(height: 10),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          child: TextField(
                            controller: searchCtrl,
                            onChanged: (value) {
                              final query = value.trim().toLowerCase();
                              setModal(() {
                                filtered = allCountries.where((country) {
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
                              prefixIcon: const Icon(Icons.search, size: 16),
                              isDense: true,
                              filled: true,
                              fillColor: Colors.grey.shade50,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide(
                                  color: Colors.grey.shade300,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Flexible(
                          child: ListView.separated(
                            shrinkWrap: true,
                            padding: const EdgeInsets.fromLTRB(8, 0, 8, 10),
                            itemCount: filtered.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 3),
                            itemBuilder: (ctx, index) {
                              final country = filtered[index];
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
      ),
      validator: validator,
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(top: 20, bottom: 10),
      child: Text(
        title,
        style: GoogleFonts.poppins(
          fontSize: 15,
          fontWeight: FontWeight.w600,
          color: deepPurple,
        ),
      ),
    );
  }

  Widget _buildPhoneField() {
    return TextFormField(
      key: _phoneKey,
      controller: _phoneNumberController,
      focusNode: _phoneFocusNode,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      keyboardType: const TextInputType.numberWithOptions(decimal: false),
      decoration: InputDecoration(
        labelText: 'Phone Number',
        labelStyle: TextStyle(color: deepPurple.withValues(alpha: 0.7)),
        filled: true,
        fillColor: Colors.white,
        prefixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 0),
        prefixIcon: Padding(
          padding: const EdgeInsets.only(left: 6, right: 4),
          child: GestureDetector(
            onTap: () async {
              final picked = await _showCountryPickerSheet(
                current: _selectedPhoneCountry,
                showPhoneCode: true,
              );
              if (picked != null) {
                setState(() {
                  _selectedPhoneCountry = picked;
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

  Widget _buildCountrySelector() {
    return Container(
      key: _countryKey,
      child: FormField<String>(
      initialValue: _selectedLocationCountry.name,
      validator: (value) {
        final countryName = value?.trim() ?? '';
        if (countryName.isEmpty) {
          return 'Country is required';
        }
        return null;
      },
      builder: (field) {
        final borderColor = field.hasError ? errorRed : Colors.transparent;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            GestureDetector(
              onTap: () async {
                final picked = await _showCountryPickerSheet(
                  current: _selectedLocationCountry,
                  showPhoneCode: false,
                );
                if (picked != null &&
                    picked.countryCode !=
                        _selectedLocationCountry.countryCode) {
                  setState(() {
                    _selectedLocationCountry = picked;
                    _selectedCity = null;
                    _countryCities = const [];
                    _cityLoadError = null;
                  });
                  field.didChange(picked.name);
                  await _loadCitiesForCountry();
                }
              },
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 14,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(15),
                  border: Border.all(color: borderColor),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.public, color: vibrantOrange),
                    const SizedBox(width: 12),
                    CountryFlagImage(
                      countryCode: _selectedLocationCountry.countryCode,
                      width: 26,
                      height: 18,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _selectedLocationCountry.name,
                        style: GoogleFonts.poppins(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    const Icon(Icons.keyboard_arrow_down_rounded),
                  ],
                ),
              ),
            ),
            if (field.hasError) ...[
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Text(
                  field.errorText!,
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    color: errorRed,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ],
        );
      },
      ),
    );
  }

  Widget _buildDropdown({
    GlobalKey? fieldKey,
    required String label,
    required IconData icon,
    required String? value,
    required List<String> items,
    required ValueChanged<String?>? onChanged,
    String? Function(String?)? validator,
  }) {
    return Container(
      key: fieldKey,
      child: DropdownButtonFormField<String>(
      initialValue: value,
      decoration: InputDecoration(
        labelText: label,
        labelStyle: TextStyle(color: deepPurple.withValues(alpha: 0.7)),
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
      ),
      items: items
          .map((item) => DropdownMenuItem(value: item, child: Text(item)))
          .toList(),
      onChanged: onChanged,
      validator: validator,
      ),
    );
  }

  Widget _buildCityInput() {
    return Container(
      key: _cityKey,
      child: FormField<String>(
      initialValue: _selectedCity,
      validator: (value) {
        final resolvedCity = (value ?? _selectedCity)?.trim() ?? '';

        if (_selectedLocationCountry.name.trim().isEmpty) {
          return 'Country is required';
        }

        if (_isLoadingCities && resolvedCity.isEmpty) {
          return 'Please wait for cities to finish loading';
        }

        if (resolvedCity.isNotEmpty) {
          return null;
        }

        if (_cityLoadError != null || _countryCities.isEmpty) {
          return 'City is unavailable for the selected country';
        }

        if (resolvedCity.isEmpty) {
          return 'City is required';
        }

        return null;
      },
      builder: (field) {
        final hasError = field.hasError;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: _isLoadingCities || _countryCities.isEmpty
                  ? null
                  : () async {
                      final selected = await _showCityPickerSheet();
                      if (selected != null) {
                        setState(() => _selectedCity = selected);
                        field.didChange(selected);
                      }
                    },
              child: InputDecorator(
                decoration: InputDecoration(
                  labelText: 'City',
                  labelStyle: TextStyle(
                    color: deepPurple.withValues(alpha: 0.7),
                  ),
                  prefixIcon: const Icon(
                    Icons.location_city_outlined,
                    color: vibrantOrange,
                  ),
                  suffixIcon: _isLoadingCities
                      ? const Padding(
                          padding: EdgeInsets.all(14),
                          child: SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2.2),
                          ),
                        )
                      : _cityLoadError != null
                      ? IconButton(
                          tooltip: 'Retry cities',
                          onPressed: () => _loadCitiesForCountry(),
                          icon: const Icon(
                            Icons.refresh_rounded,
                            color: deepPurple,
                          ),
                        )
                      : const Icon(
                          Icons.keyboard_arrow_down_rounded,
                          color: deepPurple,
                        ),
                  filled: true,
                  fillColor: _isLoadingCities
                      ? Colors.grey.shade100
                      : Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(18),
                    borderSide: BorderSide.none,
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(18),
                    borderSide: const BorderSide(
                      color: vibrantOrange,
                      width: 2,
                    ),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(18),
                    borderSide: BorderSide(
                      color: hasError ? errorRed : Colors.transparent,
                    ),
                  ),
                ),
                child: Text(
                  _selectedCity?.trim().isNotEmpty == true
                      ? _selectedCity!
                      : _isLoadingCities
                      ? 'Loading cities...'
                      : _cityLoadError != null
                      ? 'No cities available'
                      : _countryCities.isEmpty
                      ? 'Select a country to load cities'
                      : 'Search and select city',
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    color: _selectedCity?.trim().isNotEmpty == true
                        ? Colors.black87
                        : Colors.grey.shade500,
                    fontWeight: _selectedCity?.trim().isNotEmpty == true
                        ? FontWeight.w500
                        : FontWeight.w400,
                  ),
                ),
              ),
            ),
            if (field.hasError) ...[
              const SizedBox(height: 8),
              Text(
                field.errorText!,
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  color: errorRed,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
            if (_cityLoadError != null) ...[
              const SizedBox(height: 8),
              Text(
                _cityLoadError!,
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  color: errorRed,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ],
        );
      },
      ),
    );
  }

  Future<String?> _showCityPickerSheet() async {
    String? selectedCity;
    final cities = List<String>.from(_countryCities);

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final searchController = TextEditingController();
        List<String> filteredCities = List<String>.from(cities);

        return StatefulBuilder(
          builder: (context, setModalState) {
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
                    width: 420,
                    constraints: BoxConstraints(
                      maxHeight: MediaQuery.of(ctx).size.height * 0.62,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(24),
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
                          width: 36,
                          height: 4,
                          decoration: BoxDecoration(
                            color: Colors.grey.shade300,
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          'Select City',
                          style: GoogleFonts.poppins(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: deepPurple,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          child: TextField(
                            controller: searchController,
                            autofocus: true,
                            onChanged: (value) {
                              final query = value.trim().toLowerCase();
                              setModalState(() {
                                filteredCities = cities
                                    .where(
                                      (city) =>
                                          city.toLowerCase().contains(query),
                                    )
                                    .toList();
                              });
                            },
                            decoration: InputDecoration(
                              hintText: 'Search city',
                              prefixIcon: const Icon(
                                Icons.search_rounded,
                                size: 18,
                              ),
                              filled: true,
                              fillColor: Colors.grey.shade50,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 14,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(16),
                                borderSide: BorderSide.none,
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(16),
                                borderSide: const BorderSide(
                                  color: vibrantOrange,
                                  width: 1.4,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Expanded(
                          child: filteredCities.isEmpty
                              ? Center(
                                  child: Text(
                                    'No cities found',
                                    style: GoogleFonts.poppins(
                                      color: Colors.grey.shade500,
                                      fontSize: 13,
                                    ),
                                  ),
                                )
                              : ListView.separated(
                                  padding: const EdgeInsets.fromLTRB(
                                    12,
                                    0,
                                    12,
                                    12,
                                  ),
                                  itemCount: filteredCities.length,
                                  separatorBuilder: (_, __) =>
                                      const SizedBox(height: 6),
                                  itemBuilder: (context, index) {
                                    final city = filteredCities[index];
                                    final isSelected = city == _selectedCity;
                                    return InkWell(
                                      borderRadius: BorderRadius.circular(16),
                                      onTap: () {
                                        selectedCity = city;
                                        Navigator.pop(ctx);
                                      },
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 14,
                                          vertical: 14,
                                        ),
                                        decoration: BoxDecoration(
                                          color: isSelected
                                              ? vibrantOrange.withValues(
                                                  alpha: 0.1,
                                                )
                                              : Colors.white,
                                          borderRadius: BorderRadius.circular(
                                            16,
                                          ),
                                          border: Border.all(
                                            color: isSelected
                                                ? vibrantOrange.withValues(
                                                    alpha: 0.4,
                                                  )
                                                : Colors.grey.shade200,
                                          ),
                                        ),
                                        child: Row(
                                          children: [
                                            Icon(
                                              Icons.location_city_rounded,
                                              size: 18,
                                              color: isSelected
                                                  ? vibrantOrange
                                                  : deepPurple,
                                            ),
                                            const SizedBox(width: 10),
                                            Expanded(
                                              child: Text(
                                                city,
                                                style: GoogleFonts.poppins(
                                                  fontSize: 14,
                                                  fontWeight: FontWeight.w500,
                                                  color: deepPurple,
                                                ),
                                              ),
                                            ),
                                            if (isSelected)
                                              const Icon(
                                                Icons.check_circle_rounded,
                                                color: vibrantOrange,
                                                size: 18,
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

    return selectedCity;
  }

  String _generateBranchId() => 'BR${DateTime.now().millisecondsSinceEpoch}';

  String _generateBranchCode(String branchName) {
    final namePart = branchName
        .trim()
        .split(RegExp(r'\s+'))
        .take(3)
        .map((word) => word.replaceAll(RegExp(r'[^A-Za-z0-9]'), ''))
        .where((word) => word.isNotEmpty)
        .map((word) => word.substring(0, word.length > 3 ? 3 : word.length))
        .join()
        .toUpperCase();
    final cityPart = (_selectedCity ?? 'MAIN')
        .replaceAll(RegExp(r'[^A-Za-z0-9]'), '')
        .toUpperCase();
    return '${namePart.isEmpty ? 'BRN' : namePart}-${cityPart.substring(0, cityPart.length > 3 ? 3 : cityPart.length)}';
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) {
      await _focusFirstInvalidField();
      return;
    }
    _updateFullPhoneNumber();
    setState(() => _isLoading = true);

    final branchName = _branchNameController.text.trim();
    final city = _selectedCity;
    final branchType = _selectedBranchType;
    final employeeCount = int.parse(_numberOfEmployeesController.text.trim());

    final result = await AuthService().saveBranches(
      branches: [
        {
          'name': branchName,
          'branch_name': branchName,
          'owner_email': widget.email,
          'branch_type': branchType,
          'number_of_employees': employeeCount,
          if (_emailAddressController.text.trim().isNotEmpty)
            'email': _emailAddressController.text.trim().toLowerCase(),
          if (_emailAddressController.text.trim().isNotEmpty)
            'email_address': _emailAddressController.text.trim().toLowerCase(),
          'address': _addressController.text.trim(),
          if (city != null && city.isNotEmpty) 'city': city,
          'suburb': _suburbController.text.trim(),
          'country': _selectedLocationCountry.name,
          if (_fullPhoneNumber != null) 'phone': _fullPhoneNumber,
          if (_fullPhoneNumber != null) 'phone_number': _fullPhoneNumber,
        },
      ],
    );

    if (!mounted) return;
    setState(() => _isLoading = false);

    if (result['success'] == true) {
      final branchForSave = <String, dynamic>{
        'branch_name': branchName,
        'owner_email': widget.email,
        'branch_type': branchType,
        'number_of_employees': employeeCount,
        'address': _addressController.text.trim(),
        if (city != null && city.isNotEmpty) 'city': city,
        'suburb': _suburbController.text.trim(),
        'country': _selectedLocationCountry.name,
        if (_fullPhoneNumber != null) 'phone_number': _fullPhoneNumber,
        if (_emailAddressController.text.trim().isNotEmpty)
          'email_address': _emailAddressController.text.trim().toLowerCase(),
      };
      if (!mounted) return;

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => ReviewScreen(
            email: widget.email,
            businessDataForSave: widget.businessDataForSave,
            branchesDataForSave: [branchForSave],
            maxEnabledStep: 6,
          ),
        ),
      );
    } else {
      String errorMessage = result['message']?.toString() ?? '';
      if (result['errors'] is Map<String, dynamic>) {
        final errors = result['errors'] as Map<String, dynamic>;
        if (errors.isNotEmpty) {
          final first = errors.values.first;
          if (first is List && first.isNotEmpty) {
            errorMessage = first.first.toString();
          }
        }
      }
      SuccessDialog.showCenteredDialog(
        context: context,
        title: 'Failed to save',
        message: errorMessage,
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
                          currentStep: 5,
                          email: widget.email,
                          allowNavigation: true,
                          maxEnabledStep: widget.maxEnabledStep,
                          businessDataOverride: widget.businessDataForSave,
                          branchesDataOverride: widget.initialData != null
                              ? [widget.initialData!]
                              : null,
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
                                                Icons.account_tree_outlined,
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
                                              onPressed: _showBranchInfoSheet,
                                              tooltip: 'Branch help',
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
                                        'Branch Details',
                                        style: GoogleFonts.pacifico(
                                          fontSize: 24,
                                          color: deepPurple,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 18),
                                    _buildSectionHeader('Branch Information'),
                                    _buildTextField(
                                      fieldKey: _branchNameKey,
                                      controller: _branchNameController,
                                      focusNode: _branchNameFocusNode,
                                      label: 'Branch Name *',
                                      icon: Icons.store_outlined,
                                      hint: 'e.g. Harare CBD Branch',
                                      validator: (value) =>
                                          value == null || value.trim().isEmpty
                                          ? 'Branch name is required'
                                          : null,
                                    ),
                                    const SizedBox(height: 16),
                                    _buildDropdown(
                                      fieldKey: _branchTypeKey,
                                      label: 'Branch Type *',
                                      icon: Icons.category_outlined,
                                      value: _selectedBranchType,
                                      items: _branchTypes,
                                      onChanged: (value) => setState(
                                        () => _selectedBranchType = value,
                                      ),
                                      validator: (value) => value == null
                                          ? 'Branch type is required'
                                          : null,
                                    ),
                                    const SizedBox(height: 16),
                                    _buildTextField(
                                      fieldKey: _employeesKey,
                                      controller: _numberOfEmployeesController,
                                      focusNode: _employeesFocusNode,
                                      label: 'Number of Employees *',
                                      icon: Icons.people_outline,
                                      keyboardType: TextInputType.number,
                                      hint: 'e.g. 18',
                                      inputFormatters: [
                                        FilteringTextInputFormatter.digitsOnly,
                                        LengthLimitingTextInputFormatter(4),
                                      ],
                                      validator: (value) {
                                        if (value == null ||
                                            value.trim().isEmpty) {
                                          return 'Number of employees is required';
                                        }
                                        if (int.tryParse(value.trim()) ==
                                            null) {
                                          return 'Enter a valid number';
                                        }
                                        return null;
                                      },
                                    ),
                                    _buildSectionHeader('Location Details'),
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
                                    const SizedBox(height: 16),
                                    _buildCityInput(),
                                    const SizedBox(height: 16),
                                    _buildTextField(
                                      fieldKey: _suburbKey,
                                      controller: _suburbController,
                                      focusNode: _suburbFocusNode,
                                      label: 'Suburb *',
                                      icon: Icons.holiday_village_outlined,
                                      hint: 'CBD',
                                      validator: (value) =>
                                          value == null || value.trim().isEmpty
                                          ? 'Suburb is required'
                                          : null,
                                    ),
                                    const SizedBox(height: 16),
                                    _buildTextField(
                                      fieldKey: _addressKey,
                                      controller: _addressController,
                                      focusNode: _addressFocusNode,
                                      label: 'Address *',
                                      icon: Icons.location_on_outlined,
                                      hint: '123 Samora Machel Avenue',
                                      validator: (value) =>
                                          value == null || value.trim().isEmpty
                                          ? 'Address is required'
                                          : null,
                                    ),
                                    _buildSectionHeader('Contact Details'),
                                    _buildPhoneField(),
                                    const SizedBox(height: 16),
                                    _buildTextField(
                                      fieldKey: _emailKey,
                                      controller: _emailAddressController,
                                      focusNode: _emailFocusNode,
                                      label: 'Branch Email',
                                      icon: Icons.alternate_email,
                                      keyboardType: TextInputType.emailAddress,
                                      hint: 'harare.branch@example.com',
                                      inputFormatters: [
                                        FilteringTextInputFormatter.deny(
                                          RegExp(r'\s'),
                                        ),
                                      ],
                                      validator: (value) {
                                        final text = value?.trim() ?? '';
                                        if (text.isEmpty) return null;
                                        return RegExp(
                                              r'^[^@]+@[^@]+\.[^@]+$',
                                            ).hasMatch(text)
                                            ? null
                                            : 'Enter a valid email';
                                      },
                                    ),
                                    const SizedBox(height: 32),
                                    SizedBox(
                                      width: double.infinity,
                                      height: 52,
                                      child: ElevatedButton(
                                        onPressed: _isLoading ? null : _submit,
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: vibrantOrange,
                                          foregroundColor: Colors.white,
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(
                                              26,
                                            ),
                                          ),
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
