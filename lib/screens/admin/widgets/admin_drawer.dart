import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../../constants/app_constants.dart';
import '../../../constants/colors.dart';
import '../admin_shell.dart';

class AdminDrawer extends StatelessWidget {
  const AdminDrawer({
    super.key,
    required this.adminName,
    required this.profileBytes,
    required this.profileFile,
    required this.selected,
    required this.onPickProfile,
    required this.onSelect,
    this.isSidebar = false,
  });

  final String adminName;
  final Uint8List? profileBytes;
  final File? profileFile;

  final AdminPage selected;
  final VoidCallback onPickProfile;
  final ValueChanged<AdminPage> onSelect;

  final bool isSidebar;

  @override
  Widget build(BuildContext context) {
    ImageProvider? image;
    if (profileBytes != null) image = MemoryImage(profileBytes!);
    if (profileFile != null) image = FileImage(profileFile!);

    final initials = adminName.trim().isEmpty
        ? 'A'
        : adminName.trim().split(RegExp(r'\s+')).take(2).map((s) => s[0]).join().toUpperCase();

    return Container(
      width: isSidebar ? 240 : null,
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 14),
      decoration: const BoxDecoration(color: veryDarkPurple),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ✅ Mutengesi brand with LIGHT background
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: kWhite.withValues(alpha: 0.08), // light background on dark drawer
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: kWhite.withValues(alpha: 0.08)),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(colors: [deepPurple, vibrantOrange]),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.point_of_sale_rounded, color: kWhite, size: 22),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    AppConstants.appName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          color: kWhite,
                          fontWeight: FontWeight.w500,
                          fontSize: 16,
                        ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),

          // ✅ Gradient divider line (no "Navigation", no "Manage")
          Container(
            height: 2,
            width: double.infinity,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(99),
              gradient: const LinearGradient(colors: [deepPurple, vibrantOrange]),
            ),
          ),

          const SizedBox(height: 14),

          // Profile (tap to pick image)
          InkWell(
            onTap: onPickProfile,
            borderRadius: BorderRadius.circular(16),
            child: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 18,
                    backgroundColor: vibrantOrange.withValues(alpha: 0.15),
                    backgroundImage: image,
                    child: image == null
                        ? Text(
                            initials,
                            style: const TextStyle(
                              color: vibrantOrange,
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                            ),
                          )
                        : null,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      adminName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: white90,
                            fontWeight: FontWeight.w400,
                            fontSize: 13,
                          ),
                    ),
                  ),
                  const Icon(Icons.camera_alt_rounded, size: 18, color: white70),
                ],
              ),
            ),
          ),

          const SizedBox(height: 14),

          _NavItem(
            selected: selected == AdminPage.dashboard,
            icon: Icons.dashboard_rounded,
            label: 'Dashboard',
            onTap: () => onSelect(AdminPage.dashboard),
          ),
          _NavItem(
            selected: selected == AdminPage.owners,
            icon: Icons.person_rounded,
            label: 'Owners',
            onTap: () => onSelect(AdminPage.owners),
          ),
          _NavItem(
            selected: selected == AdminPage.companies,
            icon: Icons.apartment_rounded,
            label: 'Businesses',
            onTap: () => onSelect(AdminPage.companies),
          ),
          _NavItem(
            selected: selected == AdminPage.branches,
            icon: Icons.storefront_rounded,
            label: 'Branches',
            onTap: () => onSelect(AdminPage.branches),
          ),

          const Spacer(),

          Text(
            AppConstants.copyright,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: white70,
                  fontWeight: FontWeight.w400,
                ),
          ),
        ],
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.selected,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final bool selected;
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final itemColor = selected ? vibrantOrange : white80;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          color: selected ? Colors.white.withValues(alpha: 0.08) : Colors.transparent,
        ),
        child: Row(
          children: [
            Icon(icon, color: itemColor, size: 20),
            const SizedBox(width: 10),
            Text(
              label,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: itemColor,
                    fontWeight: FontWeight.w400,
                    fontSize: 13,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}
