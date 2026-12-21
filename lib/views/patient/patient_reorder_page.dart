import 'package:dawak/storage/auth_session_storage.dart';
import 'package:dawak/views/patient/patient_requests_history_page.dart';
import 'package:dawak/views/views_constants/app_colors.dart';
import 'package:dawak/views/views_constants/app_text_constants.dart';
import 'package:dawak/views/widgets/app_text.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

class PatientReorderPage extends StatelessWidget {
  const PatientReorderPage({super.key, this.sessionStorage});

  final AuthSessionStorage? sessionStorage;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        foregroundColor: AppColors.primary,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(Icons.arrow_back),
          tooltip: context.tr('cancel'),
        ),
        title: AppText(
          text: 'previousOrders',
          style: AppTextConstants.headingStyle(
            context,
          ).copyWith(fontSize: 22, color: AppColors.primary),
        ),
      ),
      body: SafeArea(
        top: false,
        child: PatientRequestsHistoryPage(
          sessionStorage: sessionStorage,
          showTitle: false,
          onRequestSelected: (request) =>
              Navigator.of(context).pop<Map<String, dynamic>>(request),
        ),
      ),
    );
  }
}
