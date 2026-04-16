import 'package:flutter/material.dart';

import '../../../constants/app_constants.dart';
import '../../../constants/colors.dart';
import '../dashboard.dart';

class AddDialog extends StatefulWidget {
  const AddDialog({super.key, required this.section});
  final AdminSection section;

  @override
  State<AddDialog> createState() => _AddDialogState();
}

class _AddDialogState extends State<AddDialog> {
  final _formKey = GlobalKey<FormState>();

  // Owner
  final name = TextEditingController();
  final email = TextEditingController();
  final phone1 = TextEditingController();
  final phone2 = TextEditingController();

  // Company
  final businessName = TextEditingController();
  final ownerName = TextEditingController();
  final companyEmail = TextEditingController();
  final phone = TextEditingController();
  final website = TextEditingController();

  // Branch
  final companyName = TextEditingController();
  final branchName = TextEditingController();
  final category = TextEditingController();
  final city = TextEditingController();
  final address = TextEditingController();
  final location = TextEditingController();
  final operationMode = TextEditingController();
  bool isOnline = false;

  @override
  void dispose() {
    name.dispose();
    email.dispose();
    phone1.dispose();
    phone2.dispose();
    businessName.dispose();
    ownerName.dispose();
    companyEmail.dispose();
    phone.dispose();
    website.dispose();
    companyName.dispose();
    branchName.dispose();
    category.dispose();
    city.dispose();
    address.dispose();
    location.dispose();
    operationMode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final title = switch (widget.section) {
      AdminSection.owners => "Add Business Owner",
      AdminSection.companies => "Add Company",
      AdminSection.branches => "Add Branch",
    };

    return Dialog(
      insetPadding: const EdgeInsets.all(16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Form(
            key: _formKey,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          title,
                          style: Theme.of(context).textTheme.titleLarge?.copyWith(
                                fontWeight: FontWeight.w900,
                                color: veryDarkPurple,
                              ),
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _buildFields(widget.section),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                            side: BorderSide(color: deepPurple.withValues(alpha: 0.25)),
                            padding: const EdgeInsets.symmetric(vertical: 14),
                          ),
                          onPressed: () => Navigator.pop(context),
                          child: const Text("Cancel"),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: vibrantOrange,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                            padding: const EdgeInsets.symmetric(vertical: 14),
                          ),
                          onPressed: _save,
                          child: const Text("Save"),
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
    );
  }

  Widget _buildFields(AdminSection s) {
    switch (s) {
      case AdminSection.owners:
        return _TwoCol(
          children: [
            _field(name, "Name", icon: Icons.badge_rounded),
            _field(email, "Email", icon: Icons.email_rounded, isEmail: true),
            _field(phone1, "Phone 1", icon: Icons.phone_android_rounded, isPhone: true),
            _field(phone2, "Phone 2", icon: Icons.phone_iphone_rounded, isPhone: true, optional: true),
          ],
        );

      case AdminSection.companies:
        return _TwoCol(
          children: [
            _field(businessName, "Business name", icon: Icons.business_rounded),
            _field(ownerName, "Owner name", icon: Icons.person_pin_rounded),
            _field(companyEmail, "Email", icon: Icons.alternate_email_rounded, isEmail: true),
            _field(phone, "Phone", icon: Icons.call_rounded, isPhone: true),
            _field(website, "Website", icon: Icons.language_rounded, optional: true),
          ],
        );

      case AdminSection.branches:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _TwoCol(
              children: [
                _field(companyName, "Company name", icon: Icons.apartment_rounded),
                _field(branchName, "Branch name", icon: Icons.storefront_rounded),
                _field(category, "Category", icon: Icons.category_rounded),
                _field(city, "City", icon: Icons.location_city_rounded),
                _field(address, "Address", icon: Icons.home_work_rounded),
                _field(location, "Location (lat,lng / plus code)", icon: Icons.my_location_rounded, optional: true),
                _field(operationMode, "Operation mode", icon: Icons.sync_alt_rounded),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Switch(
                  value: isOnline,
                  activeThumbColor: vibrantOrange,
                  onChanged: (v) => setState(() => isOnline = v),
                ),
                const SizedBox(width: 6),
                Text(
                  isOnline ? "is_online: true" : "is_online: false",
                  style: const TextStyle(color: veryDarkPurple, fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ],
        );
    }
  }

  Widget _field(
    TextEditingController c,
    String label, {
    required IconData icon,
    bool isEmail = false,
    bool isPhone = false,
    bool optional = false,
  }) {
    return TextFormField(
      controller: c,
      keyboardType: isEmail
          ? TextInputType.emailAddress
          : isPhone
              ? TextInputType.phone
              : TextInputType.text,
      validator: (v) {
        final value = (v ?? "").trim();
        if (!optional && value.isEmpty) return "Required";
        if (isEmail && value.isNotEmpty && !value.contains("@")) return AppConstants.validEmailRequired;
        if (isPhone && value.isNotEmpty && value.length < 7) return "Phone looks too short";
        return null;
      },
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon),
        filled: true,
        fillColor: const Color(0xFFF3F1FA),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: vibrantOrange, width: 1.7),
        ),
      ),
    );
  }

  void _save() {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final data = switch (widget.section) {
      AdminSection.owners => {
          "name": name.text.trim(),
          "email": email.text.trim(),
          "phone1": phone1.text.trim(),
          "phone2": phone2.text.trim(),
        },
      AdminSection.companies => {
          "business_name": businessName.text.trim(),
          "owner_name": ownerName.text.trim(),
          "email": companyEmail.text.trim(),
          "phone": phone.text.trim(),
          "website": website.text.trim(),
        },
      AdminSection.branches => {
          "company_name": companyName.text.trim(),
          "name": branchName.text.trim(),
          "category": category.text.trim(),
          "city": city.text.trim(),
          "address": address.text.trim(),
          "location": location.text.trim(),
          "operation_mode": operationMode.text.trim(),
          "is_online": isOnline,
        },
    };

    Navigator.pop(context, data);
  }
}

class _TwoCol extends StatelessWidget {
  const _TwoCol({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    final twoCol = w >= 520;

    if (!twoCol) {
      return Column(
        children: children.map((c) => Padding(padding: const EdgeInsets.only(bottom: 12), child: c)).toList(),
      );
    }

    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: children
          .map((c) => SizedBox(
                width: (w > 820 ? 760 : w) / 2 - 22,
                child: c,
              ))
          .toList(),
    );
  }
}
