import 'dart:io';


import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../constants/app_constants.dart';
import '../../constants/colors.dart';

import 'widgets/admin_widgets.dart';
import 'widgets/admin_add_dialog.dart';

class AdminDashboardPage extends StatefulWidget {
  const AdminDashboardPage({super.key});

  @override
  State<AdminDashboardPage> createState() => _AdminDashboardPageState();
}

enum AdminSection { owners, companies, branches }

class _AdminDashboardPageState extends State<AdminDashboardPage> {
  AdminSection section = AdminSection.owners;

  final List<Map<String, dynamic>> owners = [];
  final List<Map<String, dynamic>> companies = [];
  final List<Map<String, dynamic>> branches = [];

  final TextEditingController _searchController = TextEditingController();
  String _query = "";

  // Drawer profile only
  final ImagePicker _picker = ImagePicker();
  File? _profileFile;
  Uint8List? _profileBytes; // web
  final String adminName = "Admin";

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    final isDesktop = w >= 1100;

    return Scaffold(
      backgroundColor: const Color(0xFFF6F6FB),
      body: SafeArea(
        child: Row(
          children: [
            if (isDesktop)
              Sidebar(
                adminName: adminName,
                profileBytes: _profileBytes,
                profileFile: _profileFile,
                onPickProfile: _pickProfileImage,
                selected: section,
                onSelect: _onSelectSection,
              ),
            Expanded(
              child: Column(
                children: [
                  TopBar(
                    isDesktop: isDesktop,
                    title: _titleFor(section),
                    subtitle: AppConstants.appTagline,
                    searchController: _searchController,
                    onSearchChanged: (v) => setState(() => _query = v.trim()),
                    onOpenDrawer: () => Scaffold.of(context).openDrawer(),
                    onAdd: () => _openAddDialog(context, section),
                  ),
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                      child: Column(
                        children: [
                          StatsRow(
                            ownersCount: owners.length,
                            companiesCount: companies.length,
                            branchesCount: branches.length,
                          ),
                          const SizedBox(height: 14),
                          SectionCard(
                            title: _titleFor(section),
                            subtitle: "Add, view and manage records",
                            child: _buildList(section),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),

      drawer: isDesktop
          ? null
          : Drawer(
              child: SafeArea(
                child: Sidebar(
                  adminName: adminName,
                  profileBytes: _profileBytes,
                  profileFile: _profileFile,
                  onPickProfile: _pickProfileImage,
                  selected: section,
                  onSelect: (s) {
                    Navigator.pop(context);
                    _onSelectSection(s);
                  },
                ),
              ),
            ),

      bottomNavigationBar: isDesktop
          ? null
          : BottomNav(
              selected: section,
              onSelect: _onSelectSection,
            ),
    );
  }

  void _onSelectSection(AdminSection s) {
    setState(() {
      section = s;
      _searchController.clear();
      _query = "";
    });
  }

  String _titleFor(AdminSection s) {
    switch (s) {
      case AdminSection.owners:
        return "Business Owners";
      case AdminSection.companies:
        return "Companies";
      case AdminSection.branches:
        return "Branches";
    }
  }

  IconData _iconFor(AdminSection s) {
    switch (s) {
      case AdminSection.owners:
        return Icons.person_rounded;
      case AdminSection.companies:
        return Icons.apartment_rounded;
      case AdminSection.branches:
        return Icons.storefront_rounded;
    }
  }

  List<Map<String, dynamic>> _filteredItems(AdminSection s) {
    final items = switch (s) {
      AdminSection.owners => owners,
      AdminSection.companies => companies,
      AdminSection.branches => branches,
    };

    if (_query.isEmpty) return items;

    final q = _query.toLowerCase();
    return items.where((item) {
      return item.values.any((v) => (v ?? "").toString().toLowerCase().contains(q));
    }).toList();
  }

  Widget _buildList(AdminSection s) {
    final items = _filteredItems(s);

    if (items.isEmpty) {
      return EmptyState(
        title: _query.isEmpty ? "No records yet" : "No results",
        subtitle: _query.isEmpty
            ? "Tap “Add” to create your first record."
            : "Try another search term.",
        icon: _query.isEmpty ? Icons.inbox_rounded : Icons.search_off_rounded,
      );
    }

    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: items.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, i) {
        final item = items[i];
        return ModernListTile(
          leadingIcon: _iconFor(s),
          title: _tileTitle(s, item),
          subtitle: _tileSubtitle(s, item),
          trailing: IconButton(
            tooltip: "Delete",
            onPressed: () => setState(() {
              switch (s) {
                case AdminSection.owners:
                  owners.remove(item);
                  break;
                case AdminSection.companies:
                  companies.remove(item);
                  break;
                case AdminSection.branches:
                  branches.remove(item);
                  break;
              }
            }),
            icon: const Icon(Icons.delete_outline_rounded),
          ),
        );
      },
    );
  }

  String _tileTitle(AdminSection s, Map<String, dynamic> item) {
    switch (s) {
      case AdminSection.owners:
        return item["name"] ?? "-";
      case AdminSection.companies:
        return item["business_name"] ?? "-";
      case AdminSection.branches:
        return item["name"] ?? "-";
    }
  }

  String _tileSubtitle(AdminSection s, Map<String, dynamic> item) {
    switch (s) {
      case AdminSection.owners:
        return "${item["email"] ?? "-"} • ${item["phone1"] ?? "-"}";
      case AdminSection.companies:
        return "${item["owner_name"] ?? "-"} • ${item["phone"] ?? "-"}";
      case AdminSection.branches:
        final online = (item["is_online"] == true) ? "Online" : "Offline";
        return "${item["company_name"] ?? "-"} • ${item["city"] ?? "-"} • $online";
    }
  }

  Future<void> _openAddDialog(BuildContext context, AdminSection s) async {
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      barrierDismissible: false,
      builder: (_) => AddDialog(section: s),
    );

    if (result == null) return;

    setState(() {
      switch (s) {
        case AdminSection.owners:
          owners.add(result);
          break;
        case AdminSection.companies:
          companies.add(result);
          break;
        case AdminSection.branches:
          branches.add(result);
          break;
      }
    });
  }

  Future<void> _pickProfileImage() async {
    if (!mounted) return;

    final choice = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (_) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                height: 4,
                width: 44,
                decoration: BoxDecoration(
                  color: Colors.black12,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              const SizedBox(height: 14),
              ListTile(
                leading: const Icon(Icons.camera_alt_rounded, color: deepPurple),
                title: const Text("Take photo"),
                onTap: () => Navigator.pop(context, "camera"),
              ),
              ListTile(
                leading: const Icon(Icons.photo_library_rounded, color: vibrantOrange),
                title: const Text("Choose from gallery"),
                onTap: () => Navigator.pop(context, "gallery"),
              ),
              const SizedBox(height: 6),
            ],
          ),
        );
      },
    );

    if (choice == null) return;

    final source = (choice == "camera") ? ImageSource.camera : ImageSource.gallery;
    final XFile? file = await _picker.pickImage(
      source: source,
      imageQuality: 80,
      maxWidth: 1024,
    );
    if (file == null) return;

    if (kIsWeb) {
      final bytes = await file.readAsBytes();
      setState(() {
        _profileBytes = bytes;
        _profileFile = null;
      });
    } else {
      setState(() {
        _profileFile = File(file.path);
        _profileBytes = null;
      });
    }
  }
}
