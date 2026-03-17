import 'package:flutter/material.dart';
import '../constants/colors.dart';

class StepIndicator extends StatelessWidget {
  final int currentStep; // 1-based: 1=Register, 2=OTP, 3=Personal, 4=Business, 5=Branches, 6=Review
  final int totalSteps;

  const StepIndicator({
    super.key,
    required this.currentStep,
    this.totalSteps = 6,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(totalSteps, (index) {
        final stepNumber = index + 1;
        final isActive = stepNumber == currentStep;
        final isPast = stepNumber < currentStep;

        return Row(
          children: [
            // Circle with number
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isActive
                    ? vibrantOrange
                    : isPast
                        ? deepPurple
                        : Colors.grey[300],
                border: Border.all(
                  color: isActive ? vibrantOrange : Colors.grey[400]!,
                  width: 2,
                ),
              ),
              child: Center(
                child: Text(
                  stepNumber.toString(),
                  style: TextStyle(
                    color: isActive || isPast ? Colors.white : Colors.grey[600],
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
              ),
            ),
            // Line between circles (except after last)
            if (index < totalSteps - 1)
              Container(
                width: 20,
                height: 2,
                color: stepNumber < currentStep ? deepPurple : Colors.grey[300],
              ),
          ],
        );
      }),
    );
  }
}