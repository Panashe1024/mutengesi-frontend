import 'package:flutter/material.dart';
import '../../../../constants/colors.dart';

class ResponsiveTiles extends StatelessWidget {
  const ResponsiveTiles({
    super.key,
    required this.children,
    this.minTileWidth = 360,
    this.gap = 12,
  });

  final List<Widget> children;
  final double minTileWidth;
  final double gap;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final available = c.maxWidth;

        // how many columns fit?
        final cols = (available / (minTileWidth + gap)).floor().clamp(1, 6);

        // exact tile width so we fill full width with NO gaps at the end
        final tileW = (available - gap * (cols - 1)) / cols;

        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: children.map((w) {
            if (w is WideTileCard) {
              return SizedBox(width: available, child: w);
            }
            return SizedBox(width: tileW, child: w);
          }).toList(),
        );
      },
    );
  }
}

class TileCard extends StatelessWidget {
  const TileCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.accent,
    required this.trailing,
    required this.child,
  });

  final String title;
  final String subtitle;
  final Color accent;
  final Widget trailing;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        color: Colors.white,
        border: Border.all(color: Colors.black12),
        boxShadow: [
          BoxShadow(
            color: veryDarkPurple.withValues(alpha: 0.06),
            blurRadius: 14,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: veryDarkPurple,
                      ),
                ),
              ),
              trailing,
            ],
          ),
          const SizedBox(height: 2),
          Text(subtitle, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.black54)),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              color: accent.withValues(alpha: 0.10),
              border: Border.all(color: accent.withValues(alpha: 0.18)),
            ),
            child: SizedBox(height: 120, child: child),
          ),
        ],
      ),
    );
  }
}

class BlackTileCard extends StatelessWidget {
  const BlackTileCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.trailing,
    required this.child,
  });

  final String title;
  final String subtitle;
  final Widget trailing;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        color: kBlack,
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
        boxShadow: [
          BoxShadow(
            color: kBlack.withValues(alpha: 0.25),
            blurRadius: 18,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w900,
                        color: kWhite,
                      ),
                ),
              ),
              trailing,
            ],
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: white80,
                ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              color: kWhite.withValues(alpha: 0.06),
              border: Border.all(color: kWhite.withValues(alpha: 0.08)),
            ),
            child: SizedBox(height: 120, child: child),
          ),
        ],
      ),
    );
  }
}

class WideTileCard extends StatelessWidget {
  const WideTileCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.trailing,
    required this.child,
  });

  final String title;
  final String subtitle;
  final Widget trailing;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        color: Colors.white,
        border: Border.all(color: Colors.black12),
        boxShadow: [
          BoxShadow(
            color: veryDarkPurple.withValues(alpha: 0.06),
            blurRadius: 14,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: veryDarkPurple,
                      ),
                ),
              ),
              trailing,
            ],
          ),
          const SizedBox(height: 2),
          Text(subtitle, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.black54)),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              color: deepPurple.withValues(alpha: 0.06),
              border: Border.all(color: deepPurple.withValues(alpha: 0.14)),
            ),
            child: SizedBox(height: 220, child: child),
          ),
        ],
      ),
    );
  }
}

class InfoLine {
  const InfoLine({required this.label, required this.value});
  final String label;
  final String value;
}

class InfoList extends StatelessWidget {
  const InfoList({super.key, required this.lines});
  final List<InfoLine> lines;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: lines
          .map(
            (l) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      l.label,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.black54),
                    ),
                  ),
                  Text(
                    l.value,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: veryDarkPurple,
                          fontWeight: FontWeight.w900,
                        ),
                  ),
                ],
              ),
            ),
          )
          .toList(),
    );
  }
}