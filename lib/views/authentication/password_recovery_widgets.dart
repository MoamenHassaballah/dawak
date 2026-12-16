import 'package:dawak/views/views_constants/app_colors.dart';
import 'package:dawak/views/views_constants/app_text_constants.dart';
import 'package:dawak/views/widgets/app_text.dart';
import 'package:flutter/material.dart';

class RecoveryErrorText extends StatelessWidget {
  const RecoveryErrorText({required this.message, super.key});

  final String message;

  @override
  Widget build(BuildContext context) {
    return AppText(
      text: message,
      translate: false,
      color: Colors.red,
      textAlign: TextAlign.center,
      style: AppTextConstants.bodyStyle(
        context,
      ).copyWith(color: Colors.red, fontSize: 14),
    );
  }
}

InputDecoration recoveryInputDecoration(
  BuildContext context,
  String label,
  IconData icon,
) {
  return InputDecoration(
    label: AppText(text: label, color: AppColors.grey),
    prefixIcon: Icon(icon, color: AppColors.primary),
    filled: true,
    fillColor: Colors.white,
    counterText: '',
    errorStyle: AppTextConstants.bodyStyle(
      context,
    ).copyWith(color: Colors.redAccent, fontSize: 12),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: BorderSide(color: AppColors.stroke),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: BorderSide(color: AppColors.stroke),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: BorderSide(color: AppColors.primary),
    ),
    errorBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: const BorderSide(color: Colors.redAccent),
    ),
  );
}

ButtonStyle recoveryButtonStyle() {
  return ElevatedButton.styleFrom(
    backgroundColor: AppColors.primary,
    fixedSize: const Size.fromHeight(50),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
  );
}
