import 'package:flutter/material.dart';

import '../../../constants/colors.dart';
import '../admin_shell.dart';

class AddDialog extends StatefulWidget {
  const AddDialog({
    super.key,
    required this.page,
    this.owners = const [],
    this.businesses = const [],
  });

  final AdminPage page;

  // for dropdowns
  final List<Map<String, dynamic>> owners;
  final List<Map<String, dynamic>> businesses;

  @override
  State<AddDialog> createState() => _AddDialogState();
}

class _AddDialogState extends State<AddDialog> {
  final formKey = GlobalKey<FormState>();

  // common controllers
  final c1 = TextEditingController();
  final c2 = TextEditingController();
  final c3 = TextEditingController();
  final c4 = TextEditingController();
  final c5 = TextEditingController();

  // owners
  String gender = 'Male';

  // branches
  String companyName = 'Select business';
  String category = 'Hardware';
  bool isOnline = true;

  @override
  void dispose() {
    c1.dispose();
    c2.dispose();
    c3.dispose();
    c4.dispose();
    c5.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final title = switch (widget.page) {
      AdminPage.owners => 'Add Owner',
      AdminPage.companies => 'Add Business',
      AdminPage.branches => 'Add Branch',
      _ => 'Add',
    };

    return Dialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
          child: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Container(
                        height: 40,
                        width: 40,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          gradient: const LinearGradient(colors: [deepPurple, vibrantOrange]),
                        ),
                        child: const Icon(Icons.add_rounded, color: Colors.white),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        title,
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w900,
                              color: veryDarkPurple,
                            ),
                      ),
                      const Spacer(),
                      IconButton(
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),

                  if (widget.page == AdminPage.owners) ..._ownerFields(),
                  if (widget.page == AdminPage.companies) ..._businessFields(),
                  if (widget.page == AdminPage.branches) ..._branchFields(),

                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.pop(context),
                          style: OutlinedButton.styleFrom(
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          ),
                          child: const Text('Cancel'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: _submit,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: vibrantOrange,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                            padding: const EdgeInsets.symmetric(vertical: 14),
                          ),
                          child: const Text('Save'),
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

  List<Widget> _ownerFields() {
    return [
      _field(
        controller: c1,
        label: 'Name',
        icon: Icons.person_rounded,
        validator: _req,
      ),
      const SizedBox(height: 10),
      _drop(
        label: 'Gender',
        icon: Icons.wc_rounded,
        value: gender,
        items: const ['Male', 'Female'],
        onChanged: (v) => setState(() => gender = v),
      ),
      const SizedBox(height: 10),
      _field(
        controller: c2,
        label: 'Email',
        icon: Icons.email_rounded,
        keyboardType: TextInputType.emailAddress,
        validator: _req,
      ),
      const SizedBox(height: 10),
      _field(
        controller: c3,
        label: 'Phone 1',
        icon: Icons.phone_rounded,
        keyboardType: TextInputType.phone,
        validator: _req,
      ),
      const SizedBox(height: 10),
      _field(
        controller: c4,
        label: 'Phone 2',
        icon: Icons.phone_in_talk_rounded,
        keyboardType: TextInputType.phone,
      ),
    ];
  }

  List<Widget> _businessFields() {
    return [
      _field(
        controller: c1,
        label: 'Business name',
        icon: Icons.apartment_rounded,
        validator: _req,
      ),
      const SizedBox(height: 10),
      _field(
        controller: c2,
        label: 'Owner name',
        icon: Icons.person_rounded,
        validator: _req,
      ),
      const SizedBox(height: 10),
      _field(
        controller: c3,
        label: 'Email',
        icon: Icons.email_rounded,
        keyboardType: TextInputType.emailAddress,
        validator: _req,
      ),
      const SizedBox(height: 10),
      _field(
        controller: c4,
        label: 'Phone',
        icon: Icons.phone_rounded,
        keyboardType: TextInputType.phone,
        validator: _req,
      ),
      const SizedBox(height: 10),
      _field(
        controller: c5,
        label: 'Website',
        icon: Icons.language_rounded,
      ),
    ];
  }

  List<Widget> _branchFields() {
    final businessNames = widget.businesses
        .map((b) => (b['business_name'] ?? b['name'] ?? '').toString().trim())
        .where((s) => s.isNotEmpty)
        .toList()
      ..sort();

    final companyItems = ['Select business', ...businessNames];

    return [
      _drop(
        label: 'Business',
        icon: Icons.apartment_rounded,
        value: companyItems.contains(companyName) ? companyName : 'Select business',
        items: companyItems,
        onChanged: (v) => setState(() => companyName = v),
      ),
      const SizedBox(height: 10),
      _field(
        controller: c1,
        label: 'Branch name',
        icon: Icons.storefront_rounded,
        validator: _req,
      ),
      const SizedBox(height: 10),
      _drop(
        label: 'Category',
        icon: Icons.category_rounded,
        value: category,
        items: const ['Hardware', 'Grocery', 'Bottle Store', 'Pharmacy', 'Clothing', 'Other'],
        onChanged: (v) => setState(() => category = v),
      ),
      const SizedBox(height: 10),
      _field(
        controller: c2,
        label: 'City',
        icon: Icons.location_city_rounded,
        validator: _req,
      ),
      const SizedBox(height: 10),
      _field(
        controller: c3,
        label: 'Address',
        icon: Icons.pin_drop_rounded,
        validator: _req,
      ),
      const SizedBox(height: 10),
      _field(
        controller: c4,
        label: 'Suburb',
        icon: Icons.map_rounded,
        validator: _req,
      ),
      const SizedBox(height: 10),
      SwitchListTile(
        value: isOnline,
        onChanged: (v) => setState(() => isOnline = v),
        title: const Text('Is online'),
        activeThumbColor: vibrantOrange,
        contentPadding: EdgeInsets.zero,
      ),
    ];
  }

  void _submit() {
    if (!(formKey.currentState?.validate() ?? false)) return;

    Map<String, dynamic> payload = {};

    if (widget.page == AdminPage.owners) {
      payload = {
        'name': c1.text.trim(),
        'gender': gender,
        'email': c2.text.trim(),
        'phone1': c3.text.trim(),
        'phone2': c4.text.trim(),
      };
    }

    if (widget.page == AdminPage.companies) {
      payload = {
        'business_name': c1.text.trim(),
        'owner_name': c2.text.trim(),
        'email': c3.text.trim(),
        'phone': c4.text.trim(),
        'website': c5.text.trim(),
      };
    }

    if (widget.page == AdminPage.branches) {
      if (companyName == 'Select business') {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please select a business')),
        );
        return;
      }
      payload = {
        'company_name': companyName,
        'name': c1.text.trim(),
        'category': category,
        'city': c2.text.trim(),
        'address': c3.text.trim(),
        'suburb': c4.text.trim(),
        'is_online': isOnline,
      };
    }

    Navigator.pop(context, payload);
  }

  String? _req(String? v) => (v == null || v.trim().isEmpty) ? 'Required' : null;

  Widget _field({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    String? Function(String?)? validator,
    TextInputType? keyboardType,
  }) {
    return TextFormField(
      controller: controller,
      validator: validator,
      keyboardType: keyboardType,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, color: deepPurple),
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
      ),
    );
  }

  Widget _drop({
    required String label,
    required IconData icon,
    required String value,
    required List<String> items,
    required ValueChanged<String> onChanged,
  }) {
    final safeValue = items.contains(value) ? value : items.first;

    return DropdownButtonFormField<String>(
      initialValue: safeValue,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, color: deepPurple),
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
      ),
      items: items.map((e) => DropdownMenuItem(value: e, child: Text(e))).toList(),
      onChanged: (v) => onChanged(v ?? safeValue),
    );
  }
}