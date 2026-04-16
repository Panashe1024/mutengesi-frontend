import 'package:flutter/material.dart';

import '../constants/colors.dart';

class ModernBackButton extends StatelessWidget {
  final VoidCallback? onPressed;
  final double topOffset;
  final double leftOffset;
  final bool floatBelowIndicatorOnMobile;

  const ModernBackButton({
    super.key,
    this.onPressed,
    this.topOffset = 0,
    this.leftOffset = 16,
    this.floatBelowIndicatorOnMobile = true,
  });

  @override
  Widget build(BuildContext context) {
    final mediaQuery = MediaQuery.of(context);
    final isMobile = mediaQuery.size.width < 600;
    final resolvedTop = mediaQuery.padding.top +
        topOffset +
        (isMobile && floatBelowIndicatorOnMobile ? 54 : 0);
    final iconColor = isMobile ? vibrantOrange : deepPurple;

    return Positioned(
      top: resolvedTop,
      left: leftOffset,
      child: Material(
        color: Colors.transparent,
        elevation: 0,
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(18),
          child: Ink(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  isMobile
                      ? vibrantOrange.withValues(alpha: 0.14)
                      : Colors.white.withValues(alpha: 0.96),
                  isMobile
                      ? Colors.white.withValues(alpha: 0.98)
                      : Colors.white.withValues(alpha: 0.82),
                ],
              ),
              border: Border.all(
                color: isMobile
                    ? vibrantOrange.withValues(alpha: 0.34)
                    : deepPurple.withValues(alpha: 0.12),
              ),
              boxShadow: [
                BoxShadow(
                  color: isMobile
                      ? vibrantOrange.withValues(alpha: 0.22)
                      : deepPurple.withValues(alpha: 0.08),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Icon(
              Icons.arrow_back_rounded,
              color: iconColor,
              size: 24,
            ),
          ),
        ),
      ),
    );
  }
}
