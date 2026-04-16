import 'dart:math' as math;

import 'package:flutter/material.dart';

class AppTextureOverlay extends StatelessWidget {
  const AppTextureOverlay({
    super.key,
    this.opacity = 0.18,
    this.minIconAlpha = 0.24,
    this.maxIconAlpha = 0.42,
  });

  final double opacity;
  final double minIconAlpha;
  final double maxIconAlpha;

  static const _anchorColors = <Color>[
    Color(0xFFB85C38),
    Color(0xFF2E8B7D),
    Color(0xFF8C4FA3),
  ];

  static const _icons = <IconData>[
    Icons.point_of_sale_outlined,
    Icons.inventory_2_outlined,
    Icons.storefront_outlined,
    Icons.account_tree_outlined,
    Icons.bar_chart_rounded,
    Icons.payments_outlined,
    Icons.receipt_long_outlined,
    Icons.shopping_cart_outlined,
    Icons.groups_2_outlined,
    Icons.local_shipping_outlined,
    Icons.qr_code_scanner_rounded,
    Icons.devices_outlined,
    Icons.warehouse_outlined,
    Icons.assessment_outlined,
    Icons.badge_outlined,
    Icons.category_outlined,
  ];

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final height = constraints.maxHeight;
          final columnCount = math.max(5, (width / 64).floor());
          final rowCount = math.max(9, (height / 64).floor() + 1);
          final cellWidth = width / columnCount;
          final cellHeight = height / rowCount;

          return Opacity(
            opacity: opacity,
            child: Stack(
              fit: StackFit.expand,
              children: [
                for (var row = 0; row < rowCount; row++)
                  for (var col = 0; col < columnCount; col++)
                    () {
                      final patternIndex = row * columnCount + col;
                      final isAnchor = (row + col) % 7 == 0;
                      final baseSize = 16 + ((row + col) % 5) * 4;
                      final iconSize = isAnchor ? baseSize + 10 : baseSize;
                      final anchorColor =
                          _anchorColors[(row + col) % _anchorColors.length];
                      return _PatternIcon(
                        icon: _icons[patternIndex % _icons.length],
                        left:
                            (col * cellWidth) +
                            (cellWidth * 0.14) +
                            (row * 6) +
                            ((row % 2) * 6),
                        top:
                            (row * cellHeight) +
                            (cellHeight * 0.12) +
                            (isAnchor ? -4 : 0),
                        size: iconSize.toDouble(),
                        rotationDegrees:
                            ((row + col) % 5 - 2) * (isAnchor ? 11.0 : 9.0),
                        minAlpha: minIconAlpha,
                        maxAlpha: maxIconAlpha,
                        color: isAnchor
                            ? anchorColor
                            : (row + col).isEven
                            ? const Color(0xFF6A3B5C)
                            : const Color(0xFFD97A2B),
                      );
                    }(),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _PatternIcon extends StatelessWidget {
  const _PatternIcon({
    required this.icon,
    required this.left,
    required this.top,
    required this.size,
    required this.rotationDegrees,
    required this.color,
    required this.minAlpha,
    required this.maxAlpha,
  });

  final IconData icon;
  final double left;
  final double top;
  final double size;
  final double rotationDegrees;
  final Color color;
  final double minAlpha;
  final double maxAlpha;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: left,
      top: top,
      child: Transform.rotate(
        angle: rotationDegrees * math.pi / 180,
        child: Icon(
          icon,
          size: size,
          color: color.withValues(
            alpha: (minAlpha + ((size - 16) / 16) * 0.18).clamp(
              minAlpha,
              maxAlpha,
            ),
          ),
        ),
      ),
    );
  }
}
