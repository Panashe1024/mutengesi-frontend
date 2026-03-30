import 'package:flutter/material.dart';
import 'personal_details_screen.dart';
import 'business_details_screen.dart';
import 'branch_details_screen.dart';
import 'review_screen.dart';
import '../home_screen.dart';

class OnboardingRouter {
  static Widget getScreen({
    required int currentStep,
    required String email,
    String? businessReference,
    Map<String, dynamic>? personalData,
    Map<String, dynamic>? businessData,
    List<dynamic>? branchesData,
    int? maxEnabledStep,
  }) {
    final resolvedMaxEnabledStep =
        maxEnabledStep ?? _indicatorStepForCurrentStep(currentStep);

    switch (currentStep) {
      case 0:
        return PersonalDetailsScreen(
          email: email,
          initialData: personalData,
          maxEnabledStep: resolvedMaxEnabledStep,
          businessDataForSave: businessData,
          branchesDataForSave: branchesData
              ?.whereType<Map>()
              .map((branch) => Map<String, dynamic>.from(branch))
              .toList(),
        );
      case 1:
        return BusinessDetailsScreen(
          email: email,
          initialData: businessData,
          maxEnabledStep: resolvedMaxEnabledStep,
          branchesDataForSave: branchesData
              ?.whereType<Map>()
              .map((branch) => Map<String, dynamic>.from(branch))
              .toList(),
        );
      case 2:
        return BranchDetailsScreen(
          email: email,
          businessReference: businessReference ?? '',
          maxEnabledStep: resolvedMaxEnabledStep,
          businessDataForSave: businessData,
          initialData: branchesData?.isNotEmpty == true
              ? branchesData!.first as Map<String, dynamic>?
              : null,
        );
      case 3:
        return ReviewScreen(
          email: email,
          personalDataForSave: personalData,
          businessDataForSave: businessData,
          branchesDataForSave: branchesData
              ?.whereType<Map>()
              .map((branch) => Map<String, dynamic>.from(branch))
              .toList(),
          maxEnabledStep: resolvedMaxEnabledStep,
        );
      case 4:
        return HomeScreen();
      default:
        return PersonalDetailsScreen(
          email: email,
          initialData: personalData,
          maxEnabledStep: resolvedMaxEnabledStep,
          businessDataForSave: businessData,
          branchesDataForSave: branchesData
              ?.whereType<Map>()
              .map((branch) => Map<String, dynamic>.from(branch))
              .toList(),
        );
    }
  }

  static int _indicatorStepForCurrentStep(int currentStep) {
    switch (currentStep) {
      case 0:
        return 3;
      case 1:
        return 4;
      case 2:
        return 5;
      case 3:
      case 4:
        return 6;
      default:
        return 3;
    }
  }
}
