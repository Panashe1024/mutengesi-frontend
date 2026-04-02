import 'package:flutter/material.dart';

import '../constants/colors.dart';

class OnboardingHeaderLine extends StatelessWidget {
  const OnboardingHeaderLine({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 6,
      margin: const EdgeInsets.symmetric(horizontal: 24),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        gradient: LinearGradient(
          colors: [
            vibrantOrange.withOpacity(0.85),
            Colors.orangeAccent.withOpacity(0.72),
            deepPurple.withOpacity(0.6),
          ],
        ),
        boxShadow: [
          BoxShadow(
            color: vibrantOrange.withOpacity(0.24),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
    );
  }
}
