import 'package:dawak/views/pharmacy/pharmacy_requests_widget.dart';
import 'package:dawak/views/views_constants/app_colors.dart';
import 'package:dawak/views/views_constants/app_text_constants.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

class PharmacyMainRequestsPage extends StatefulWidget {
  const PharmacyMainRequestsPage({
    super.key,
    this.requestStream,
    this.onSubmitResponse,
    this.onMarkUnavailable,
  });

  final Stream<List<PharmacyRequest>>? requestStream;
  final ValueChanged<PharmacyRequestResponse>? onSubmitResponse;
  final ValueChanged<PharmacyRequest>? onMarkUnavailable;

  @override
  State<PharmacyMainRequestsPage> createState() =>
      _PharmacyMainRequestsPageState();
}

class _PharmacyMainRequestsPageState extends State<PharmacyMainRequestsPage> {
  static const _requests = [
    PharmacyRequest(
      id: 'request-1',
      medicineNameKey: 'concorName',
      detailsKey: 'tabletPack',
      receivedMinutesAgo: 2,
      responseMinutesRemaining: 7,
      availablePharmacies: 2,
      isNew: true,
    ),
    PharmacyRequest(
      id: 'request-2',
      medicineNameKey: 'augmentinName',
      detailsKey: 'syrupBottle',
      receivedMinutesAgo: 6,
      responseMinutesRemaining: 4,
      availablePharmacies: 4,
    ),
  ];

  Widget _topBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 14),
      child: Row(
        children: [
          IconButton(
            onPressed: () {},
            icon: Icon(Icons.notifications_none, color: AppColors.primary),
          ),
          const Spacer(),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                context.tr('pharmacyDashboard'),
                style: AppTextConstants.subheadingStyle(
                  context,
                ).copyWith(color: AppColors.primary, fontSize: 21),
              ),
              Text(
                context.tr('pharmacyName'),
                style: AppTextConstants.bodyStyle(
                  context,
                ).copyWith(color: AppColors.accent2, fontSize: 13),
              ),
            ],
          ),
          const SizedBox(width: 10),
          CircleAvatar(
            backgroundColor: AppColors.primary,
            child: const Icon(Icons.person_outline, color: Colors.white),
          ),
        ],
      ),
    );
  }

  Widget _welcomeCard() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 18),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [AppColors.primary, const Color(0xFF006273)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.18),
            blurRadius: 12,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: const Color(0xFF00765F),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          context.tr('receivingRequests'),
                          style: AppTextConstants.bodyStyle(
                            context,
                          ).copyWith(color: Colors.white, fontSize: 12),
                        ),
                        const SizedBox(width: 6),
                        const Icon(Icons.circle, size: 8, color: Colors.white),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 22),
                Row(
                  children: [
                    const Icon(Icons.waving_hand, color: Color(0xFFFFC44D)),
                    const SizedBox(width: 7),
                    Flexible(
                      child: Text(
                        context.tr('pharmacyGreeting'),
                        style: AppTextConstants.subheadingStyle(
                          context,
                        ).copyWith(color: Colors.white, fontSize: 18),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Icon(
                      Icons.location_on_outlined,
                      color: Colors.teal.shade100,
                      size: 19,
                    ),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(
                        context.tr('notProvided'),
                        style: AppTextConstants.bodyStyle(
                          context,
                        ).copyWith(color: Colors.white70, fontSize: 13),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Container(
            width: 62,
            height: 62,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Icon(
              Icons.local_pharmacy_outlined,
              color: Colors.white,
              size: 34,
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(String title, {Widget? trailing}) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 22, 18, 12),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: AppTextConstants.subheadingStyle(
                context,
              ).copyWith(color: AppColors.primary, fontSize: 19),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }

  Widget _statCard({
    required String label,
    required String value,
    required Color color,
    String? footnote,
  }) {
    return Expanded(
      child: Container(
        constraints: const BoxConstraints(minHeight: 103),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 13),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: AppColors.stroke.withValues(alpha: 0.5)),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              label,
              textAlign: TextAlign.center,
              style: AppTextConstants.bodyStyle(
                context,
              ).copyWith(color: AppColors.grey, fontSize: 12),
            ),
            const SizedBox(height: 8),
            Text(
              value,
              style: AppTextConstants.headingStyle(
                context,
              ).copyWith(color: color, fontSize: 24),
            ),
            if (footnote != null) ...[
              const SizedBox(height: 3),
              Text(
                footnote,
                textAlign: TextAlign.center,
                style: AppTextConstants.bodyStyle(
                  context,
                ).copyWith(color: color, fontSize: 11),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _todayStats() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: Row(
        children: [
          _statCard(
            label: context.tr('requestsReceived'),
            value: '28',
            color: AppColors.primary,
            footnote: '+14%',
          ),
          const SizedBox(width: 9),
          _statCard(
            label: context.tr('responsesSent'),
            value: '22',
            color: AppColors.accent2,
            footnote: context.tr('requestStatusResponding'),
          ),
          const SizedBox(width: 9),
          _statCard(
            label: context.tr('awaitingResponse'),
            value: '6',
            color: Colors.red.shade700,
            footnote: context.tr('requestStatusNew'),
          ),
        ],
      ),
    );
  }

  Widget _performanceCard() {
    return Container(
      margin: const EdgeInsets.fromLTRB(18, 18, 18, 20),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: const Color(0xFFF0F2FF),
        border: Border.all(color: AppColors.stroke),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: const Color(0xFF8BEBD0),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(Icons.task_alt, color: AppColors.accent2, size: 28),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${context.tr('responseRate')}: 96%',
                  style: AppTextConstants.subheadingStyle(
                    context,
                  ).copyWith(color: AppColors.primary, fontSize: 14),
                ),
                const SizedBox(height: 4),
                Text(
                  context.tr('completedToday', namedArgs: {'minutes': '3'}),
                  style: AppTextConstants.bodyStyle(
                    context,
                  ).copyWith(color: AppColors.grey, fontSize: 12),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          OutlinedButton(
            onPressed: () {},
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.primary,
              backgroundColor: Colors.white,
              side: BorderSide(color: AppColors.stroke),
            ),
            child: Text(
              context.tr('viewPerformance'),
              style: AppTextConstants.bodyStyle(context).copyWith(fontSize: 11),
            ),
          ),
        ],
      ),
    );
  }

  void _showIntegrationPending() {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(context.tr('pharmacyRequestIntegrationPending'))),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _topBar(),
          _welcomeCard(),
          _sectionTitle(
            context.tr('quickStatsToday'),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.circle, size: 8, color: AppColors.accent2),
                const SizedBox(width: 5),
                Text(
                  context.tr('liveUpdates'),
                  style: AppTextConstants.bodyStyle(
                    context,
                  ).copyWith(color: AppColors.accent2, fontSize: 12),
                ),
              ],
            ),
          ),
          _todayStats(),
          PharmacyRequestsWidget(
            initialRequests: _requests,
            requestStream: widget.requestStream,
            onSubmitResponse:
                widget.onSubmitResponse ?? (_) => _showIntegrationPending(),
            onMarkUnavailable:
                widget.onMarkUnavailable ?? (_) => _showIntegrationPending(),
          ),
          _performanceCard(),
        ],
      ),
    );
  }
}
