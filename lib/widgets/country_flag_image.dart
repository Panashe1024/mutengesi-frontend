import 'package:flutter/material.dart';

class CountryFlagImage extends StatelessWidget {
  final String countryCode;
  final double width;
  final double height;
  final double borderRadius;

  const CountryFlagImage({
    super.key,
    required this.countryCode,
    this.width = 24,
    this.height = 18,
    this.borderRadius = 4,
  });

  @override
  Widget build(BuildContext context) {
    final normalizedCode = countryCode.toLowerCase();

    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: Image.asset(
        'assets/flags/$normalizedCode.png',
        width: width,
        height: height,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) {
          return Container(
            width: width,
            height: height,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: Colors.grey.shade200,
              borderRadius: BorderRadius.circular(borderRadius),
            ),
            child: Text(
              normalizedCode.toUpperCase(),
              style: TextStyle(
                fontSize: width * 0.34,
                fontWeight: FontWeight.w700,
                color: Colors.grey.shade700,
              ),
            ),
          );
        },
      ),
    );
  }
}
