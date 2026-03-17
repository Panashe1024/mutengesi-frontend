import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:country_picker/country_picker.dart';

import '../../constants/colors.dart';
import '../../constants/app_constants.dart';
import '../../services/auth_service.dart';
import '../../constants/dialog.dart';
import '../../widgets/auth_footer.dart';
import '../../widgets/step_indicator.dart';

class BranchDetailsScreen extends StatefulWidget {
  final String email; // authenticated user's email
  final String businessReference; // from previous screen

  const BranchDetailsScreen({
    super.key,
    required this.email,
    required this.businessReference,
  });

  @override
  State<BranchDetailsScreen> createState() => _BranchDetailsScreenState();
}

class _BranchDetailsScreenState extends State<BranchDetailsScreen>
    with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();

  // Controllers for all fields
  final _branchIdController = TextEditingController();
  final _branchNameController = TextEditingController();
  final _branchCodeController = TextEditingController();
  final _ownerEmailController = TextEditingController();
  final _addressController = TextEditingController();
  final _cityController = TextEditingController();
  final _suburbController = TextEditingController();
  final _provinceController = TextEditingController();
  final _countryController = TextEditingController();
  final _phoneNumberController = TextEditingController();
  final _emailAddressController = TextEditingController();
  final _numberOfEmployeesController = TextEditingController();

  // Dropdown for branch type
  String? _selectedBranchType;
  final List<String> _branchTypes = ['Retail', 'Warehouse', 'Office'];

  // Phone country code
  late Country _selectedPhoneCountry;
  String? _fullPhoneNumber;

  bool _isLoading = false;

  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;

  @override
  void initState() {
    super.initState();

    // Default to Zimbabwe for phone
    _selectedPhoneCountry = CountryService().findByCode('ZW')!;

    // Prefill owner email with authenticated email
    _ownerEmailController.text = widget.email;

    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );

    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeIn),
    );

    _slideAnimation = Tween<Offset>(begin: const Offset(0, 0.1), end: Offset.zero).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeOut),
    );

    _animationController.forward();
  }

  @override
  void dispose() {
    _branchIdController.dispose();
    _branchNameController.dispose();
    _branchCodeController.dispose();
    _ownerEmailController.dispose();
    _addressController.dispose();
    _cityController.dispose();
    _suburbController.dispose();
    _provinceController.dispose();
    _countryController.dispose();
    _phoneNumberController.dispose();
    _emailAddressController.dispose();
    _numberOfEmployeesController.dispose();
    _animationController.dispose();
    super.dispose();
  }

  void _updateFullPhoneNumber() {
    final localNumber = _phoneNumberController.text.trim();
    if (localNumber.isEmpty) {
      _fullPhoneNumber = null;
      return;
    }
    _fullPhoneNumber = '+${_selectedPhoneCountry.phoneCode}$localNumber';
  }

  Future<void> _showCountryPickerForPhone() async {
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
                          color: Colors.black.withOpacity(0.14),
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
                                filteredCountries = allCountries.where((country) {
                                  return country.name.toLowerCase().contains(query) ||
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
                                borderSide: BorderSide(color: Colors.grey.shade300),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide(color: Colors.grey.shade300),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide(color: vibrantOrange, width: 1.2),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Expanded(
                          child: ListView.separated(
                            padding: const EdgeInsets.fromLTRB(8, 0, 8, 10),
                            itemCount: filteredCountries.length,
                            separatorBuilder: (_, __) => const SizedBox(height: 3),
                            itemBuilder: (context, index) {
                              final country = filteredCountries[index];
                              final isSelected = country.countryCode == _selectedPhoneCountry.countryCode;

                              return InkWell(
                                borderRadius: BorderRadius.circular(10),
                                onTap: () {
                                  setState(() {
                                    _selectedPhoneCountry = country;
                                    _updateFullPhoneNumber();
                                  });
                                  Navigator.pop(context);
                                },
                                child: Container(
                                  height: 34,
                                  padding: const EdgeInsets.symmetric(horizontal: 10),
                                  decoration: BoxDecoration(
                                    color: isSelected ? vibrantOrange.withOpacity(0.08) : Colors.white,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: isSelected ? vibrantOrange.withOpacity(0.28) : Colors.grey.shade200,
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Text(
                                        country.flagEmoji,
                                        style: const TextStyle(fontSize: 16),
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

  Future<void> _showCountryPickerForName() async {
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
                    width: 200,
                    constraints: BoxConstraints(
                      maxHeight: MediaQuery.of(context).size.height * 0.5,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.14),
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
                                filteredCountries = allCountries.where((country) {
                                  return country.name.toLowerCase().contains(query);
                                }).toList();
                              });
                            },
                            decoration: InputDecoration(
                              hintText: 'Search country',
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
                                borderSide: BorderSide(color: Colors.grey.shade300),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide(color: Colors.grey.shade300),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide(color: vibrantOrange, width: 1.2),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Expanded(
                          child: ListView.separated(
                            padding: const EdgeInsets.fromLTRB(8, 0, 8, 10),
                            itemCount: filteredCountries.length,
                            separatorBuilder: (_, __) => const SizedBox(height: 3),
                            itemBuilder: (context, index) {
                              final country = filteredCountries[index];
                              final isSelected = country.name == _countryController.text;

                              return InkWell(
                                borderRadius: BorderRadius.circular(10),
                                onTap: () {
                                  setState(() {
                                    _countryController.text = country.name;
                                  });
                                  Navigator.pop(context);
                                },
                                child: Container(
                                  height: 34,
                                  padding: const EdgeInsets.symmetric(horizontal: 10),
                                  decoration: BoxDecoration(
                                    color: isSelected ? vibrantOrange.withOpacity(0.08) : Colors.white,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: isSelected ? vibrantOrange.withOpacity(0.28) : Colors.grey.shade200,
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Text(
                                        country.flagEmoji,
                                        style: const TextStyle(fontSize: 16),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          country.name,
                                          overflow: TextOverflow.ellipsis,
                                          style: GoogleFonts.poppins(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w500,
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

  Widget _buildPhoneField() {
    return TextFormField(
      controller: _phoneNumberController,
      keyboardType: const TextInputType.numberWithOptions(decimal: false),
      style: GoogleFonts.poppins(
        fontSize: 14,
        fontWeight: FontWeight.w500,
        color: Colors.black87,
      ),
      decoration: InputDecoration(
        labelText: 'Phone Number (optional)',
        labelStyle: TextStyle(color: deepPurple.withOpacity(0.7)),
        hintText: 'Phone number',
        hintStyle: GoogleFonts.poppins(
          color: Colors.grey.shade400,
          fontSize: 13,
        ),
        filled: true,
        fillColor: Colors.white,
        prefixIconConstraints: const BoxConstraints(
          minWidth: 0,
          minHeight: 0,
        ),
        prefixIcon: Padding(
          padding: const EdgeInsets.only(left: 6, right: 8),
          child: GestureDetector(
            onTap: _showCountryPickerForPhone,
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
                  Text(
                    _selectedPhoneCountry.flagEmoji,
                    style: const TextStyle(fontSize: 18),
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
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      ),
      validator: (value) {
        final text = value?.trim() ?? '';
        if (text.isEmpty) return null; // optional
        if (!RegExp(r'^[0-9]+$').hasMatch(text)) {
          return 'Only digits allowed';
        }
        if (text.length < 7) {
          return 'Enter a valid phone number';
        }
        return null;
      },
      onChanged: (_) => _updateFullPhoneNumber(),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(top: 16, bottom: 8),
      child: Text(
        title,
        style: GoogleFonts.poppins(
          fontSize: 16,
          fontWeight: FontWeight.w600,
          color: deepPurple,
        ),
      ),
    );
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    _updateFullPhoneNumber();

    setState(() => _isLoading = true);

    final result = await AuthService().createBranch(
      branchId: _branchIdController.text.trim(),
      businessReference: widget.businessReference, // from previous screen
      branchName: _branchNameController.text.trim(),
      branchCode: _branchCodeController.text.trim(),
      ownerEmail: _ownerEmailController.text.trim(),
      address: _addressController.text.trim().isEmpty ? null : _addressController.text.trim(),
      city: _cityController.text.trim().isEmpty ? null : _cityController.text.trim(),
      suburb: _suburbController.text.trim().isEmpty ? null : _suburbController.text.trim(),
      province: _provinceController.text.trim().isEmpty ? null : _provinceController.text.trim(),
      country: _countryController.text.trim().isEmpty ? null : _countryController.text.trim(),
      phoneNumber: _fullPhoneNumber,
      emailAddress: _emailAddressController.text.trim().isEmpty ? null : _emailAddressController.text.trim(),
      branchType: _selectedBranchType!,
      numberOfEmployees: int.parse(_numberOfEmployeesController.text.trim()),
    );

    setState(() => _isLoading = false);

    if (!mounted) return;

    if (result['success']) {
      SuccessDialog.showCenteredDialog(
        context: context,
        title: 'Success!',
        message: 'Branch details saved. Proceed to review.',
        icon: Icons.check_circle,
        iconColor: successGreen,
        onPositivePressed: () {
          Navigator.of(context).pop();
          // TODO: Navigate to Review screen (step 6)
        },
      );
    } else {
      SuccessDialog.showCenteredDialog(
        context: context,
        title: 'Failed to save',
        message: result['message'] ?? 'Please check your details.',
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
                  vibrantOrange.withOpacity(0.05),
                  deepPurple.withOpacity(0.08),
                  darkPurple.withOpacity(0.1),
                  veryDarkPurple.withOpacity(0.05),
                ],
              ),
            ),
          ),

          // Back button
          Positioned(
            top: 16,
            left: 16,
            child: IconButton(
              icon: Icon(Icons.arrow_back, color: deepPurple, size: 28),
              onPressed: () => Navigator.pop(context),
            ),
          ),

          // Step indicator (step 5)
          const Positioned(
            top: 16,
            left: 0,
            right: 0,
            child: StepIndicator(currentStep: 5),
          ),

          Center(
            child: SingleChildScrollView(
              padding: EdgeInsets.only(
                top: 80,
                bottom: 80,
                left: isDesktop ? 32 : 16,
                right: isDesktop ? 32 : 16,
              ),
              child: Container(
                constraints: const BoxConstraints(maxWidth: 500),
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
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Icon
                          Center(
                            child: Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [vibrantOrange, deepPurple],
                                ),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.account_tree_outlined,
                                color: Colors.white,
                                size: 40,
                              ),
                            ),
                          ),
                          const SizedBox(height: 20),
                          Center(
                            child: Text(
                              'Branch Details',
                              style: GoogleFonts.pacifico(
                                fontSize: 28,
                                color: deepPurple,
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Center(
                            child: Text(
                              'Add your first branch',
                              style: GoogleFonts.poppins(
                                fontSize: 16,
                                color: Colors.grey[600],
                              ),
                            ),
                          ),
                          const SizedBox(height: 30),
                          Form(
                            key: _formKey,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // SECTION: Branch Information
                                _buildSectionHeader('Branch Information'),
                                const SizedBox(height: 8),

                                // Branch ID
                                TextFormField(
                                  controller: _branchIdController,
                                  decoration: InputDecoration(
                                    labelText: 'Branch ID *',
                                    labelStyle: TextStyle(color: deepPurple.withOpacity(0.7)),
                                    prefixIcon: Icon(Icons.badge, color: vibrantOrange),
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
                                    if (value == null || value.trim().isEmpty) {
                                      return 'Branch ID is required';
                                    }
                                    return null;
                                  },
                                ),
                                const SizedBox(height: 16),

                                // Branch Name
                                TextFormField(
                                  controller: _branchNameController,
                                  decoration: InputDecoration(
                                    labelText: 'Branch Name *',
                                    labelStyle: TextStyle(color: deepPurple.withOpacity(0.7)),
                                    prefixIcon: Icon(Icons.store, color: vibrantOrange),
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
                                    if (value == null || value.trim().isEmpty) {
                                      return 'Branch name is required';
                                    }
                                    return null;
                                  },
                                ),
                                const SizedBox(height: 16),

                                // Branch Code
                                TextFormField(
                                  controller: _branchCodeController,
                                  decoration: InputDecoration(
                                    labelText: 'Branch Code *',
                                    labelStyle: TextStyle(color: deepPurple.withOpacity(0.7)),
                                    prefixIcon: Icon(Icons.code, color: vibrantOrange),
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
                                    if (value == null || value.trim().isEmpty) {
                                      return 'Branch code is required';
                                    }
                                    return null;
                                  },
                                ),
                                const SizedBox(height: 16),

                                // Owner Email
                                TextFormField(
                                  controller: _ownerEmailController,
                                  decoration: InputDecoration(
                                    labelText: 'Owner Email *',
                                    labelStyle: TextStyle(color: deepPurple.withOpacity(0.7)),
                                    prefixIcon: Icon(Icons.email, color: vibrantOrange),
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
                                    if (value == null || value.trim().isEmpty) {
                                      return 'Owner email is required';
                                    }
                                    if (!RegExp(r'^[^@]+@[^@]+\.[^@]+').hasMatch(value)) {
                                      return 'Enter a valid email';
                                    }
                                    return null;
                                  },
                                ),
                                const SizedBox(height: 16),

                                // Branch Type dropdown
                                DropdownButtonFormField<String>(
                                  value: _selectedBranchType,
                                  decoration: InputDecoration(
                                    labelText: 'Branch Type *',
                                    labelStyle: TextStyle(color: deepPurple.withOpacity(0.7)),
                                    prefixIcon: Icon(Icons.category, color: vibrantOrange),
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
                                  items: _branchTypes.map((type) {
                                    return DropdownMenuItem(
                                      value: type,
                                      child: Text(type),
                                    );
                                  }).toList(),
                                  onChanged: (value) {
                                    setState(() {
                                      _selectedBranchType = value;
                                    });
                                  },
                                  validator: (value) {
                                    if (value == null) {
                                      return 'Branch type is required';
                                    }
                                    return null;
                                  },
                                ),
                                const SizedBox(height: 16),

                                // Number of Employees
                                TextFormField(
                                  controller: _numberOfEmployeesController,
                                  keyboardType: TextInputType.number,
                                  decoration: InputDecoration(
                                    labelText: 'Number of Employees *',
                                    labelStyle: TextStyle(color: deepPurple.withOpacity(0.7)),
                                    prefixIcon: Icon(Icons.people, color: vibrantOrange),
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
                                    if (value == null || value.trim().isEmpty) {
                                      return 'Number of employees is required';
                                    }
                                    if (int.tryParse(value) == null) {
                                      return 'Enter a valid number';
                                    }
                                    return null;
                                  },
                                ),
                                const SizedBox(height: 16),

                                // SECTION: Location Details
                                _buildSectionHeader('Location Details'),
                                const SizedBox(height: 8),

                                // Address (optional)
                                TextFormField(
                                  controller: _addressController,
                                  decoration: InputDecoration(
                                    labelText: 'Address (optional)',
                                    labelStyle: TextStyle(color: deepPurple.withOpacity(0.7)),
                                    prefixIcon: Icon(Icons.location_on, color: vibrantOrange),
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
                                ),
                                const SizedBox(height: 16),

                                // City (optional)
                                TextFormField(
                                  controller: _cityController,
                                  decoration: InputDecoration(
                                    labelText: 'City (optional)',
                                    labelStyle: TextStyle(color: deepPurple.withOpacity(0.7)),
                                    prefixIcon: Icon(Icons.location_city, color: vibrantOrange),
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
                                ),
                                const SizedBox(height: 16),

                                // Suburb (optional)
                                TextFormField(
                                  controller: _suburbController,
                                  decoration: InputDecoration(
                                    labelText: 'Suburb (optional)',
                                    labelStyle: TextStyle(color: deepPurple.withOpacity(0.7)),
                                    prefixIcon: Icon(Icons.location_on, color: vibrantOrange),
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
                                ),
                                const SizedBox(height: 16),

                                // Province (optional)
                                TextFormField(
                                  controller: _provinceController,
                                  decoration: InputDecoration(
                                    labelText: 'Province (optional)',
                                    labelStyle: TextStyle(color: deepPurple.withOpacity(0.7)),
                                    prefixIcon: Icon(Icons.map, color: vibrantOrange),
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
                                ),
                                const SizedBox(height: 16),

                                // Country (optional) with picker
                                GestureDetector(
                                  onTap: _showCountryPickerForName,
                                  child: AbsorbPointer(
                                    child: TextFormField(
                                      controller: _countryController,
                                      decoration: InputDecoration(
                                        labelText: 'Country (optional)',
                                        labelStyle: TextStyle(color: deepPurple.withOpacity(0.7)),
                                        prefixIcon: Icon(Icons.public, color: vibrantOrange),
                                        suffixIcon: Icon(Icons.arrow_drop_down, color: deepPurple),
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
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 16),

                                // SECTION: Contact Details
                                _buildSectionHeader('Contact Details'),
                                const SizedBox(height: 8),

                                // Phone number with country code (optional)
                                _buildPhoneField(),
                                const SizedBox(height: 16),

                                // Email Address (optional)
                                TextFormField(
                                  controller: _emailAddressController,
                                  keyboardType: TextInputType.emailAddress,
                                  decoration: InputDecoration(
                                    labelText: 'Branch Email (optional)',
                                    labelStyle: TextStyle(color: deepPurple.withOpacity(0.7)),
                                    prefixIcon: Icon(Icons.alternate_email, color: vibrantOrange),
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
                                    if (value != null && value.isNotEmpty) {
                                      if (!RegExp(r'^[^@]+@[^@]+\.[^@]+').hasMatch(value)) {
                                        return 'Enter a valid email';
                                      }
                                    }
                                    return null;
                                  },
                                ),
                                const SizedBox(height: 30),

                                // Submit button
                                SizedBox(
                                  width: double.infinity,
                                  height: 50,
                                  child: ElevatedButton(
                                    onPressed: _isLoading ? null : _submit,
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
      bottomNavigationBar: const AuthFooter(),
    );
  }
}