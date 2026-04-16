import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../../constants/app_constants.dart';
import '../../../constants/colors.dart';
import '../dashboard.dart';

class TopBar extends StatelessWidget {
  const TopBar({
    super.key,
    required this.isDesktop,
    required this.title,
    required this.subtitle,
    required this.searchController,
    required this.onSearchChanged,
    required this.onOpenDrawer,
    required this.onAdd,
  });

  final bool isDesktop;
  final String title;
  final String subtitle;

  final TextEditingController searchController;
  final ValueChanged<String> onSearchChanged;

  final VoidCallback onOpenDrawer;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    final showSearchField = w >= 900;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Row(
        children: [
          if (!isDesktop)
            IconButton(
              onPressed: onOpenDrawer,
              icon: const Icon(Icons.menu_rounded),
            ),
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [deepPurple, vibrantOrange]),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.point_of_sale_rounded, color: kWhite, size: 32),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: veryDarkPurple,
                      ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Colors.black54),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          if (showSearchField)
            SizedBox(
              width: 320,
              child: TextField(
                controller: searchController,
                onChanged: onSearchChanged,
                decoration: InputDecoration(
                  hintText: "Search...",
                  prefixIcon: const Icon(Icons.search_rounded),
                  filled: true,
                  fillColor: Colors.white,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            )
          else
            IconButton(
              tooltip: "Search",
              icon: const Icon(Icons.search_rounded),
              onPressed: () {
                showDialog(
                  context: context,
                  builder: (_) => SearchDialog(
                    controller: searchController,
                    onChanged: onSearchChanged,
                  ),
                );
              },
            ),
          const SizedBox(width: 10),
          AddButton(onPressed: onAdd),
        ],
      ),
    );
  }
}

class SearchDialog extends StatelessWidget {
  const SearchDialog({super.key, required this.controller, required this.onChanged});
  final TextEditingController controller;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    "Search",
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: veryDarkPurple),
                  ),
                ),
                IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close_rounded)),
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              controller: controller,
              autofocus: true,
              onChanged: onChanged,
              decoration: InputDecoration(
                hintText: "Type to search...",
                prefixIcon: const Icon(Icons.search_rounded),
                filled: true,
                fillColor: const Color(0xFFF3F1FA),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: TextButton(
                style: TextButton.styleFrom(
                  foregroundColor: Colors.white,
                  backgroundColor: deepPurple,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
                onPressed: () => Navigator.pop(context),
                child: const Text("Done"),
              ),
            )
          ],
        ),
      ),
    );
  }
}

class AddButton extends StatelessWidget {
  const AddButton({super.key, required this.onPressed});
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: const LinearGradient(colors: [vibrantOrange, deepPurple]),
        boxShadow: [
          BoxShadow(
            color: deepPurple.withValues(alpha: 0.18),
            blurRadius: 18,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: TextButton.icon(
        onPressed: onPressed,
        style: TextButton.styleFrom(
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
        icon: const Icon(Icons.add_rounded, size: 18),
        label: const Text("Add"),
      ),
    );
  }
}

class Sidebar extends StatelessWidget {
  const Sidebar({
    super.key,
    required this.adminName,
    required this.profileBytes,
    required this.profileFile,
    required this.onPickProfile,
    required this.selected,
    required this.onSelect,
  });

  final String adminName;
  final Uint8List? profileBytes;
  final File? profileFile;
  final VoidCallback onPickProfile;

  final AdminSection selected;
  final ValueChanged<AdminSection> onSelect;

  @override
  Widget build(BuildContext context) {
    ImageProvider? image;
    if (profileBytes != null) image = MemoryImage(profileBytes!);
    if (profileFile != null) image = FileImage(profileFile!);

    final initials = adminName.trim().isEmpty
        ? "A"
        : adminName.trim().split(RegExp(r"\s+")).take(2).map((s) => s[0]).join().toUpperCase();

    return Container(
      width: 230,
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 14),
      decoration: const BoxDecoration(color: veryDarkPurple),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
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
                        color: Colors.white,
                        fontWeight: FontWeight.w400,
                        fontSize: 16,
                      ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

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
                            style: const TextStyle(color: vibrantOrange, fontWeight: FontWeight.w700, fontSize: 12),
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

          const SizedBox(height: 16),
          const SectionLabel(label: "MANAGE"),
          const SizedBox(height: 8),

          NavItem(
            selected: selected == AdminSection.owners,
            icon: Icons.person_rounded,
            label: "Owners",
            onTap: () => onSelect(AdminSection.owners),
          ),
          NavItem(
            selected: selected == AdminSection.companies,
            icon: Icons.apartment_rounded,
            label: "Companies",
            onTap: () => onSelect(AdminSection.companies),
          ),
          NavItem(
            selected: selected == AdminSection.branches,
            icon: Icons.storefront_rounded,
            label: "Branches",
            onTap: () => onSelect(AdminSection.branches),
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

class SectionLabel extends StatelessWidget {
  const SectionLabel({super.key, required this.label});
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(height: 1, width: 24, color: Colors.white24),
        const SizedBox(width: 10),
        Text(
          label,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: white70,
                letterSpacing: 1.2,
                fontWeight: FontWeight.w500,
              ),
        ),
        const SizedBox(width: 10),
        const Expanded(child: Divider(color: Colors.white24, height: 1)),
      ],
    );
  }
}

class NavItem extends StatelessWidget {
  const NavItem({
    super.key,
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

class BottomNav extends StatelessWidget {
  const BottomNav({super.key, required this.selected, required this.onSelect});
  final AdminSection selected;
  final ValueChanged<AdminSection> onSelect;

  @override
  Widget build(BuildContext context) {
    return NavigationBar(
      selectedIndex: selected.index,
      onDestinationSelected: (i) => onSelect(AdminSection.values[i]),
      destinations: const [
        NavigationDestination(icon: Icon(Icons.person_rounded), label: "Owners"),
        NavigationDestination(icon: Icon(Icons.apartment_rounded), label: "Companies"),
        NavigationDestination(icon: Icon(Icons.storefront_rounded), label: "Branches"),
      ],
    );
  }
}

class StatsRow extends StatelessWidget {
  const StatsRow({
    super.key,
    required this.ownersCount,
    required this.companiesCount,
    required this.branchesCount,
  });

  final int ownersCount;
  final int companiesCount;
  final int branchesCount;

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    final isWide = w >= 900;

    final cards = [
      FancyStatCard(title: "Owners", value: ownersCount.toString(), icon: Icons.person_rounded, accent: vibrantOrange),
      FancyStatCard(title: "Companies", value: companiesCount.toString(), icon: Icons.apartment_rounded, accent: deepPurple),
      FancyStatCard(title: "Branches", value: branchesCount.toString(), icon: Icons.storefront_rounded, accent: darkPurple),
    ];

    if (!isWide) {
      return Column(
        children: [
          cards[0],
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: cards[1]),
              const SizedBox(width: 12),
              Expanded(child: cards[2]),
            ],
          ),
        ],
      );
    }

    return Row(
      children: [
        Expanded(child: cards[0]),
        const SizedBox(width: 12),
        Expanded(child: cards[1]),
        const SizedBox(width: 12),
        Expanded(child: cards[2]),
      ],
    );
  }
}

class FancyStatCard extends StatelessWidget {
  const FancyStatCard({
    super.key,
    required this.title,
    required this.value,
    required this.icon,
    required this.accent,
  });

  final String title;
  final String value;
  final IconData icon;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      child: Container(
        height: 120,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          color: Colors.white,
          border: Border.all(color: Colors.black12),
        ),
        child: Stack(
          children: [
            Positioned(
              right: -20,
              top: -30,
              child: Container(
                height: 90,
                width: 90,
                decoration: BoxDecoration(shape: BoxShape.circle, color: accent.withValues(alpha: 0.10)),
              ),
            ),
            Positioned(
              right: 35,
              bottom: -35,
              child: Container(
                height: 110,
                width: 110,
                decoration: BoxDecoration(shape: BoxShape.circle, color: deepPurple.withValues(alpha: 0.06)),
              ),
            ),
            Row(
              children: [
                Container(
                  height: 48,
                  width: 48,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(18),
                    gradient: LinearGradient(colors: [accent.withValues(alpha: 0.9), deepPurple.withValues(alpha: 0.85)]),
                  ),
                  child: Icon(icon, color: Colors.white),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(title, style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Colors.black54)),
                      const SizedBox(height: 6),
                      Text(
                        value,
                        style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                              fontWeight: FontWeight.w900,
                              color: veryDarkPurple,
                            ),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.trending_up_rounded, color: accent),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class SectionCard extends StatelessWidget {
  const SectionCard({super.key, required this.title, required this.subtitle, required this.child});

  final String title;
  final String subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          color: Colors.white,
          border: Border.all(color: Colors.black12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w900,
                    color: veryDarkPurple,
                  ),
            ),
            const SizedBox(height: 2),
            Text(subtitle, style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Colors.black54)),
            const SizedBox(height: 14),
            child,
          ],
        ),
      ),
    );
  }
}

class ModernListTile extends StatelessWidget {
  const ModernListTile({
    super.key,
    required this.leadingIcon,
    required this.title,
    required this.subtitle,
    required this.trailing,
  });

  final IconData leadingIcon;
  final String title;
  final String subtitle;
  final Widget trailing;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        color: Colors.white,
        border: Border.all(color: Colors.black12),
      ),
      child: Row(
        children: [
          Container(
            height: 42,
            width: 42,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              gradient: const LinearGradient(colors: [vibrantOrange, deepPurple]),
            ),
            child: Icon(leadingIcon, color: Colors.white, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: veryDarkPurple,
                      ),
                ),
                const SizedBox(height: 2),
                Text(subtitle, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.black54)),
              ],
            ),
          ),
          trailing,
        ],
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.title, required this.subtitle, required this.icon});

  final String title;
  final String subtitle;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        color: deepPurple.withValues(alpha: 0.06),
        border: Border.all(color: deepPurple.withValues(alpha: 0.15)),
      ),
      child: Row(
        children: [
          Container(
            height: 46,
            width: 46,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              color: vibrantOrange.withValues(alpha: 0.12),
            ),
            child: Icon(icon, color: vibrantOrange),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w900,
                        color: veryDarkPurple,
                      ),
                ),
                const SizedBox(height: 2),
                Text(subtitle, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.black54)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
