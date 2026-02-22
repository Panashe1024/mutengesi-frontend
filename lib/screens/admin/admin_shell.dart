// lib/admin/admin_shell.dart
import 'dart:io';


import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../constants/colors.dart';

import 'pages/dashboard_page.dart';
import 'pages/owners_page.dart';
import 'pages/businesses_page.dart';
import 'pages/branches_page.dart';

import 'widgets/admin_drawer.dart';
import 'widgets/admin_topbar.dart';
import 'dialogs/add_dialog.dart';

enum AdminPage { dashboard, owners, companies, branches }

class AdminShell extends StatefulWidget {
  const AdminShell({super.key});

  @override
  State<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends State<AdminShell> {
  AdminPage page = AdminPage.dashboard;

  final List<Map<String, dynamic>> owners = [];
  final List<Map<String, dynamic>> companies = []; // businesses
  final List<Map<String, dynamic>> branches = [];

  final TextEditingController searchController = TextEditingController();
  String query = '';

  final ImagePicker picker = ImagePicker();
  File? profileFile;
  Uint8List? profileBytes;

  final String adminName = 'Admin';

  bool get isMobile => MediaQuery.sizeOf(context).width < 600;
  bool get isDesktop => MediaQuery.sizeOf(context).width >= 1100;

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  double _mobileDrawerWidth(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    final proposed = w * 0.78;
    return proposed.clamp(260.0, 320.0);
  }

  @override
  Widget build(BuildContext context) {
    final body = _buildBody();

    return Scaffold(
      backgroundColor: const Color(0xFFF6F6FB),
      drawer: Drawer(
        width: _mobileDrawerWidth(context),
        child: SafeArea(
          child: AdminDrawer(
            adminName: adminName,
            profileBytes: profileBytes,
            profileFile: profileFile,
            selected: page,
            onPickProfile: pickProfileImage,
            onSelect: (p) {
              Navigator.pop(context);
              setState(() {
                page = p;
                searchController.clear();
                query = '';
              });
            },
          ),
        ),
      ),
      body: SafeArea(
        child: Row(
          children: [
            if (isDesktop)
              AdminDrawer(
                adminName: adminName,
                profileBytes: profileBytes,
                profileFile: profileFile,
                selected: page,
                onPickProfile: pickProfileImage,
                onSelect: (p) {
                  setState(() {
                    page = p;
                    searchController.clear();
                    query = '';
                  });
                },
                isSidebar: true,
              ),
            Expanded(
              child: Column(
                children: [
                  AdminTopBar(
                    isDesktop: isDesktop,
                    isMobile: isMobile,
                    showTitle: !isMobile,
                    title: _titleFor(page),
                    searchController: searchController,
                    onSearchChanged: (v) => setState(() => query = v.trim()),
                  ),
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
                      child: body,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _titleFor(AdminPage p) {
    switch (p) {
      case AdminPage.dashboard:
        return 'Dashboard';
      case AdminPage.owners:
        return 'Owners';
      case AdminPage.companies:
        return 'Businesses';
      case AdminPage.branches:
        return 'Branches';
    }
  }

  Future<void> openAddDialog(AdminPage p) async {
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      barrierDismissible: false,
      builder: (_) => AddDialog(page: p),
    );

    if (result == null) return;

    setState(() {
      if (p == AdminPage.owners) owners.add(result);
      if (p == AdminPage.companies) companies.add(result);
      if (p == AdminPage.branches) branches.add(result);
    });
  }

  void deleteItem(AdminPage p, Map<String, dynamic> item) {
    setState(() {
      if (p == AdminPage.owners) owners.remove(item);
      if (p == AdminPage.companies) companies.remove(item);
      if (p == AdminPage.branches) branches.remove(item);
    });
  }

  Widget _buildBody() {
    return switch (page) {
      AdminPage.dashboard => DashboardPage(
          owners: owners,
          companies: companies,
          branches: branches,
        ),
      AdminPage.owners => OwnersPage(
          items: owners,
          searchKeyword: query, // ✅ live keyword filtering
          onAdd: () => openAddDialog(AdminPage.owners),
          onDelete: (item) => deleteItem(AdminPage.owners, item),
        ),
      AdminPage.companies => BusinessesPage(
          items: companies,
          branches: branches,
          searchKeyword: query, // ✅ live keyword filtering
          onAdd: () => openAddDialog(AdminPage.companies),
          onDelete: (item) => deleteItem(AdminPage.companies, item),
        ),
      AdminPage.branches => BranchesPage(
          items: branches,
          searchKeyword: query, // ✅ live keyword filtering
          onAdd: () => openAddDialog(AdminPage.branches),
          onDelete: (item) => deleteItem(AdminPage.branches, item),
        ),
    };
  }

  Future<void> pickProfileImage() async {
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
                title: const Text('Take photo'),
                onTap: () => Navigator.pop(context, 'camera'),
              ),
              ListTile(
                leading: const Icon(Icons.photo_library_rounded, color: vibrantOrange),
                title: const Text('Choose from gallery'),
                onTap: () => Navigator.pop(context, 'gallery'),
              ),
              const SizedBox(height: 6),
            ],
          ),
        );
      },
    );

    if (choice == null) return;

    final source = (choice == 'camera') ? ImageSource.camera : ImageSource.gallery;
    final XFile? file = await picker.pickImage(
      source: source,
      imageQuality: 80,
      maxWidth: 1024,
    );

    if (file == null) return;

    if (kIsWeb) {
      final bytes = await file.readAsBytes();
      setState(() {
        profileBytes = bytes;
        profileFile = null;
      });
    } else {
      setState(() {
        profileFile = File(file.path);
        profileBytes = null;
      });
    }
  }
}