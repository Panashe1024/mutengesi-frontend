import 'package:flutter/services.dart';

class LocalPhoneInputFormatter extends TextInputFormatter {
  const LocalPhoneInputFormatter({this.maxLength = 12});

  final int maxLength;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    var digits = newValue.text.replaceAll(RegExp(r'\D'), '');
    digits = digits.replaceFirst(RegExp(r'^0+'), '');

    if (digits.length > maxLength) {
      digits = digits.substring(0, maxLength);
    }

    return TextEditingValue(
      text: digits,
      selection: TextSelection.collapsed(offset: digits.length),
    );
  }
}
