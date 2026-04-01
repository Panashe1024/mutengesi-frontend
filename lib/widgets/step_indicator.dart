import 'package:flutter/material.dart';

import '../constants/colors.dart';
import '../screens/onboarding/onboarding_router.dart';
import '../services/auth_service.dart';
import '../services/auth_storage.dart';

class StepIndicator extends StatefulWidget {
  final int currentStep;
  final int totalSteps;
  final String? email;
  final bool allowNavigation;
  final int maxEnabledStep;
  final Map<String, dynamic>? personalDataOverride;
  final Map<String, dynamic>? businessDataOverride;
  final List<Map<String, dynamic>>? branchesDataOverride;

  const StepIndicator({
    super.key,
    required this.currentStep,
    this.totalSteps = 6,
    this.email,
    this.allowNavigation = false,
    int? maxEnabledStep,
    this.personalDataOverride,
    this.businessDataOverride,
    this.branchesDataOverride,
  }) : maxEnabledStep = maxEnabledStep ?? currentStep;

  @override
  State<StepIndicator> createState() => _StepIndicatorState();
}

class _StepIndicatorState extends State<StepIndicator>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseController;
  late final Animation<double> _ringScaleAnimation;
  late final Animation<double> _ringOpacityAnimation;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);
    _ringScaleAnimation = Tween<double>(begin: 1.0, end: 1.2).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeOut),
    );
    _ringOpacityAnimation = Tween<double>(begin: 0.55, end: 0.1).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeOut),
    );
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final maxWidth = constraints.maxWidth;
        final circleSize = maxWidth < 360
            ? 24.0
            : maxWidth < 420
                ? 28.0
                : 36.0;
        final connectorWidth = maxWidth < 360
            ? 8.0
            : maxWidth < 420
                ? 12.0
                : 20.0;
        final fontSize = circleSize < 30 ? 11.0 : 14.0;

        return Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(widget.totalSteps, (index) {
                final stepNumber = index + 1;
                final isCompletedAuthStep = _isCompletedAuthStep(stepNumber);
                final isActive = stepNumber == widget.currentStep;
                final isUnlocked = stepNumber <= widget.maxEnabledStep;
                final isClickable = widget.allowNavigation &&
                    widget.email != null &&
                    stepNumber >= 3 &&
                    stepNumber <= widget.maxEnabledStep;

                final circleColor = isCompletedAuthStep
                    ? successGreen
                    : isActive
                        ? vibrantOrange
                        : isUnlocked
                            ? deepPurple
                            : Colors.grey.shade300;

                final borderColor = isCompletedAuthStep
                    ? successGreen
                    : isActive
                        ? vibrantOrange
                        : Colors.grey.shade400;

                final connectorColor = _isCompletedAuthStep(stepNumber)
                    ? successGreen
                    : stepNumber < widget.maxEnabledStep
                        ? deepPurple
                        : Colors.grey.shade300;

                return Row(
                  children: [
                    MouseRegion(
                      cursor: isClickable
                          ? SystemMouseCursors.click
                          : SystemMouseCursors.basic,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: isClickable
                            ? () => _navigateToStep(context, stepNumber)
                            : null,
                        child: SizedBox(
                          width: circleSize + 16,
                          height: circleSize + 16,
                          child: Center(
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                if (isActive)
                                  AnimatedBuilder(
                                    animation: _pulseController,
                                    builder: (context, child) {
                                      return Transform.scale(
                                        scale: _ringScaleAnimation.value,
                                        child: Opacity(
                                          opacity: _ringOpacityAnimation.value,
                                          child: Container(
                                            width: circleSize + 10,
                                            height: circleSize + 10,
                                            decoration: BoxDecoration(
                                              shape: BoxShape.circle,
                                              border: Border.all(
                                                color: vibrantOrange,
                                                width: 2,
                                              ),
                                            ),
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                AnimatedContainer(
                                  duration: const Duration(milliseconds: 180),
                                  width: circleSize,
                                  height: circleSize,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: circleColor,
                                    border: Border.all(
                                      color: borderColor,
                                      width: circleSize < 30 ? 1.5 : 2,
                                    ),
                                    boxShadow: isCompletedAuthStep
                                        ? [
                                            BoxShadow(
                                              color: successGreen.withOpacity(0.28),
                                              blurRadius: 10,
                                              offset: const Offset(0, 4),
                                            ),
                                          ]
                                        : isActive
                                            ? [
                                                BoxShadow(
                                                  color: vibrantOrange.withOpacity(0.16),
                                                  blurRadius: 10,
                                                  offset: const Offset(0, 4),
                                                ),
                                              ]
                                            : null,
                                  ),
                                  child: Center(
                                    child: isCompletedAuthStep
                                        ? Icon(
                                            Icons.check_rounded,
                                            color: Colors.white,
                                            size: circleSize < 30 ? 15 : 20,
                                          )
                                        : Text(
                                            stepNumber.toString(),
                                            style: TextStyle(
                                              color: isUnlocked || isActive
                                                  ? Colors.white
                                                  : Colors.grey.shade600,
                                              fontWeight: FontWeight.bold,
                                              fontSize: fontSize,
                                            ),
                                          ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (index < widget.totalSteps - 1)
                      Container(
                        width: connectorWidth,
                        height: 2,
                        color: connectorColor,
                      ),
                  ],
                );
              }),
            ),
          ),
        );
      },
    );
  }

  Future<void> _navigateToStep(BuildContext context, int stepNumber) async {
    final unlockedStep = widget.maxEnabledStep > widget.currentStep
        ? widget.maxEnabledStep
        : widget.currentStep;
    if (stepNumber > unlockedStep || widget.email == null) {
      return;
    }

    final result = await AuthService().getOnboardingStatus();
    if (!context.mounted) return;

    if (result['success'] != true) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            result['message']?.toString() ?? 'Failed to load onboarding data.',
          ),
        ),
      );
      return;
    }

    final data = await AuthStorage.mergeOnboardingDrafts(
      email: widget.email!,
      onboardingData: result['data'] as Map<String, dynamic>?,
    );
    if (!context.mounted) return;
    final resolvedPersonalData = widget.personalDataOverride ??
        data['personal_data'] as Map<String, dynamic>?;
    final resolvedBusinessData = _mergeMaps(
      data['business_data'] as Map<String, dynamic>?,
      widget.businessDataOverride,
    );
    final resolvedBranchesData = widget.branchesDataOverride ??
        _normalizeBranches(data['branches_data'] as List<dynamic>?);

    final nextScreen = OnboardingRouter.getScreen(
      currentStep: _routerStepForIndicator(stepNumber),
      email: widget.email!,
      businessReference: resolvedBusinessData?['business_reference'],
      personalData: resolvedPersonalData,
      businessData: resolvedBusinessData,
      branchesData: resolvedBranchesData,
      maxEnabledStep: unlockedStep,
    );

    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => nextScreen),
    );
  }

  int _routerStepForIndicator(int stepNumber) {
    switch (stepNumber) {
      case 3:
        return 0;
      case 4:
        return 1;
      case 5:
        return 2;
      case 6:
        return 3;
      default:
        return 0;
    }
  }

  bool _isCompletedAuthStep(int stepNumber) {
    if (stepNumber == 1) {
      return widget.currentStep >= 2;
    }
    if (stepNumber == 2) {
      return widget.currentStep >= 3;
    }
    return false;
  }

  Map<String, dynamic>? _mergeMaps(
    Map<String, dynamic>? base,
    Map<String, dynamic>? override,
  ) {
    if (base == null && override == null) return null;
    return {...?base, ...?override};
  }

  List<Map<String, dynamic>>? _normalizeBranches(List<dynamic>? branches) {
    if (branches == null) return null;
    return branches
        .whereType<Map>()
        .map((branch) => Map<String, dynamic>.from(branch))
        .toList();
  }
}
