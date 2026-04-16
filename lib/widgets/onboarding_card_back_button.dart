import 'package:flutter/material.dart';

import '../constants/colors.dart';

class OnboardingCardBackButton extends StatefulWidget {
  final VoidCallback onPressed;
  final bool compact;

  const OnboardingCardBackButton({
    super.key,
    required this.onPressed,
    this.compact = false,
  });

  @override
  State<OnboardingCardBackButton> createState() =>
      _OnboardingCardBackButtonState();
}

class _OnboardingCardBackButtonState extends State<OnboardingCardBackButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _waveScale;
  late final Animation<double> _waveOpacity;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat();
    _waveScale = Tween<double>(begin: 0.9, end: 1.35).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOut),
    );
    _waveOpacity = Tween<double>(begin: 0.3, end: 0.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOut),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = widget.compact ? 40.0 : 46.0;

    return Align(
      alignment: Alignment.topLeft,
      child: SizedBox(
        width: size + 12,
        height: size + 12,
        child: Stack(
          alignment: Alignment.center,
          children: [
            AnimatedBuilder(
              animation: _controller,
              builder: (context, child) {
                return Transform.scale(
                  scale: _waveScale.value,
                  child: Opacity(
                    opacity: _waveOpacity.value,
                    child: Container(
                      width: size + 2,
                      height: size + 2,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: vibrantOrange.withValues(alpha: 0.22),
                          width: 2,
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
            Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: widget.onPressed,
                borderRadius: BorderRadius.circular(999),
                child: Ink(
                  width: size,
                  height: size,
                  child: Icon(
                    Icons.first_page_rounded,
                    color: deepPurple,
                    size: widget.compact ? 24 : 28,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
