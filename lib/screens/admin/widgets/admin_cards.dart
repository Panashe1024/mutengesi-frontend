import 'package:flutter/material.dart';

import '../../../constants/colors.dart';

class StatsRow extends StatelessWidget {
  const StatsRow({
    super.key,
    required this.ownersCount,
    required this.companiesCount,
    required this.branchesCount,
    this.compact = false,
  });

  final int ownersCount;
  final int companiesCount;
  final int branchesCount;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;

    // ✅ Mobile phones: ALL stats full width (stacked)
    final isPhone = w < 600;

    final cards = [
      FancyStatCard(
        title: 'Owners',
        value: ownersCount.toString(),
        icon: Icons.person_rounded,
        accent: vibrantOrange,
        compact: compact,
      ),
      FancyStatCard(
        title: 'Companies',
        value: companiesCount.toString(),
        icon: Icons.apartment_rounded,
        accent: deepPurple,
        compact: compact,
      ),
      FancyStatCard(
        title: 'Branches',
        value: branchesCount.toString(),
        icon: Icons.storefront_rounded,
        accent: darkPurple,
        compact: compact,
      ),
    ];

    if (isPhone) {
      return Column(
        children: [
          cards[0],
          const SizedBox(height: 12),
          cards[1],
          const SizedBox(height: 12),
          cards[2],
        ],
      );
    }

    // tablets/smaller web: old 1 + 2 layout
    final isWide = w >= 900;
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

    // wide web: 3 in a row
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
    required this.compact,
  });

  final String title;
  final String value;
  final IconData icon;
  final Color accent;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final height = compact ? 106.0 : 120.0;

    return Card(
      elevation: 0,
      child: Container(
        height: height,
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
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: accent.withValues(alpha: 0.10),
                ),
              ),
            ),
            Positioned(
              right: 35,
              bottom: -35,
              child: Container(
                height: 110,
                width: 110,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: deepPurple.withValues(alpha: 0.06),
                ),
              ),
            ),
            Row(
              children: [
                Container(
                  height: 48,
                  width: 48,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(18),
                    gradient: LinearGradient(
                      colors: [accent.withValues(alpha: 0.9), deepPurple.withValues(alpha: 0.85)],
                    ),
                  ),
                  child: Icon(icon, color: Colors.white),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        title,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Colors.black54),
                      ),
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
  const SectionCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.child,
    this.headerRight,
  });

  final String title;
  final String subtitle;
  final Widget child;
  final Widget? headerRight;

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
                if (headerRight != null) headerRight!,
              ],
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Colors.black54),
            ),
            const SizedBox(height: 14),
            child,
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
        label: const Text('Add'),
      ),
    );
  }
}
