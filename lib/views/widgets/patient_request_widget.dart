import 'package:dawak/views/views_constants/app_colors.dart';
import 'package:dawak/views/views_constants/app_text_constants.dart';
import 'package:dawak/views/widgets/app_text.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

class PatientRequestWidget extends StatelessWidget {
  const PatientRequestWidget({
    super.key,
    required this.name,
    required this.date,
    required this.acceptedCount,
    required this.rejectedCount,
    this.isActive = false,
    this.translateName = true,
    this.translateDate = true,
    this.onTap,
    this.status,
  });

  final String name;
  final String date;
  final int acceptedCount;
  final int rejectedCount;
  final bool isActive;
  final bool translateName;
  final bool translateDate;
  final VoidCallback? onTap;
  final String? status;

  @override
  Widget build(BuildContext context) {
    final card = Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 5,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  translateName ? context.tr(name) : name,
                  style: AppTextConstants.subheadingStyle(
                    context,
                  ).copyWith(fontSize: 19, color: AppColors.primary),
                ),
              ),
              const SizedBox(width: 12),
              _RequestState(isActive: isActive, status: status),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.start,
            children: [
              const Icon(Icons.access_time, color: Colors.blueGrey, size: 18),
              const SizedBox(width: 6),
              Text(
                translateDate ? context.tr(date) : date,
                style: AppTextConstants.bodyStyle(
                  context,
                ).copyWith(fontSize: 14, color: Colors.blueGrey),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _ResponseCount(
                      count: acceptedCount,
                      label: context.tr('accepted'),
                      foregroundColor: const Color(0xFF007A61),
                      backgroundColor: const Color(0xFFD0F8EC),
                      icon: Icons.check_circle_outline,
                    ),
                    _ResponseCount(
                      count: rejectedCount,
                      label: context.tr('rejected'),
                      foregroundColor: const Color(0xFFB00020),
                      backgroundColor: const Color(0xFFFFEEEE),
                      icon: Icons.cancel_outlined,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              CircleAvatar(
                radius: 22,
                backgroundColor: const Color(0xFFF0F1FF),
                child: Icon(
                  Icons.arrow_forward_ios_outlined,
                  color: AppColors.primary,
                  size: 28,
                ),
              ),
            ],
          ),
        ],
      ),
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(25),
          child: isActive
              ? Container(
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(25),
                    gradient: const LinearGradient(
                      colors: [Color(0xFF007A61), Color(0xFF78E5BF)],
                    ),
                  ),
                  child: card,
                )
              : card,
        ),
      ),
    );
  }
}

class _RequestState extends StatelessWidget {
  const _RequestState({required this.isActive, this.status});

  final bool isActive;
  final String? status;

  @override
  Widget build(BuildContext context) {
    final normalizedStatus = status?.trim().toLowerCase();
    final statusKey = switch (normalizedStatus) {
      'pending' => 'requestStatusPending',
      'active' || 'searching' || 'in_progress' => 'requestStatusActive',
      'expired' => 'requestStatusExpired',
      'completed' || 'complete' => 'requestStatusCompleted',
      'cancelled' || 'canceled' => 'requestStatusCancelled',
      _ => isActive ? 'requestStatusActive' : 'requestStatusCompleted',
    };
    final isTerminal = switch (normalizedStatus) {
      'expired' || 'completed' || 'complete' || 'cancelled' || 'canceled' =>
        true,
      'pending' || 'active' || 'searching' || 'in_progress' => false,
      _ => !isActive,
    };
    final statusColor = switch (statusKey) {
      'requestStatusPending' => const Color(0xFFD88900),
      'requestStatusActive' => const Color(0xFF007A61),
      'requestStatusExpired' => const Color(0xFFA91515),
      'requestStatusCompleted' => const Color(0xFF718096),
      'requestStatusCancelled' => const Color(0xFFB42318),
      _ => isTerminal ? Colors.red.shade700 : AppColors.primary,
    };
    final statusBackground = switch (statusKey) {
      'requestStatusExpired' => const Color(0xFFFFD7D2),
      'requestStatusCompleted' => const Color(0xFFF0F1FF),
      _ => statusColor.withValues(alpha: 0.12),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: statusBackground,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isTerminal ? Icons.check_circle_outline : Icons.circle,
            color: statusColor,
            size: 16,
          ),
          const SizedBox(width: 5),
          AppText(
            text: statusKey,
            style: AppTextConstants.bodyStyle(context).copyWith(fontSize: 13),
            color: statusColor,
          ),
        ],
      ),
    );
  }
}

class _ResponseCount extends StatelessWidget {
  const _ResponseCount({
    required this.count,
    required this.label,
    required this.foregroundColor,
    required this.backgroundColor,
    required this.icon,
  });

  final int count;
  final String label;
  final Color foregroundColor;
  final Color backgroundColor;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '$count',
            style: AppTextConstants.subheadingStyle(
              context,
            ).copyWith(fontSize: 16, color: foregroundColor),
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: AppTextConstants.bodyStyle(
              context,
            ).copyWith(fontSize: 13, color: foregroundColor),
          ),
          const SizedBox(width: 5),
          Icon(icon, size: 20, color: foregroundColor),
        ],
      ),
    );
  }
}
