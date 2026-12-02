import 'dart:async';

import 'package:dawak/network/socket_service.dart';
import 'package:dawak/storage/auth_session_storage.dart';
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
      isAvailable: false,
      isResponding: true,
    ),
    PharmacyRequest(
      id: 'request-2',
      medicineNameKey: 'augmentinName',
      detailsKey: 'syrupBottle',
      receivedMinutesAgo: 6,
      responseMinutesRemaining: 4,
      availablePharmacies: 4,
      isAvailable: false,
    ),
    PharmacyRequest(
      id: 'request-3',
      medicineNameKey: 'augmentinName',
      detailsKey: 'syrupBottle',
      receivedMinutesAgo: 10,
      responseMinutesRemaining: 0,
      availablePharmacies: 4,
      isCompleted: true,
      isAvailable: true,
    ),
  ];

  Widget _topBar() {
    return Container(
      height: 72,
      margin: const EdgeInsets.only(bottom: 28),
      padding: const EdgeInsets.symmetric(horizontal: 20),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: AppColors.stroke)),
      ),
      child: Row(
        textDirection: .ltr,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              IconButton(
                onPressed: () {},
                icon: Icon(Icons.notifications_none, color: AppColors.primary),
              ),
              Positioned(
                top: 11,
                right: 12,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: AppColors.accent,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 1.5),
                  ),
                  child: const SizedBox(width: 9, height: 9),
                ),
              ),
            ],
          ),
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
      padding: const EdgeInsets.symmetric(horizontal: 19, vertical: 18),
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
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: const Color(0xFF289C7F),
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
                          const Icon(
                            Icons.circle,
                            size: 8,
                            color: Color(0xFF83E4C6),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    const Icon(Icons.waving_hand, color: Color(0xFFFFC44D)),
                    const SizedBox(width: 7),
                    Text(
                      context.tr('pharmacyGreeting'),
                      style: AppTextConstants.subheadingStyle(
                        context,
                      ).copyWith(color: Colors.white, fontSize: 20),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  context.tr('pharmacyName'),
                  textAlign: TextAlign.end,
                  style: AppTextConstants.subheadingStyle(
                    context,
                  ).copyWith(color: Colors.white, fontSize: 17),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Icon(
                      Icons.location_on_outlined,
                      color: AppColors.accent,
                      size: 19,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      context.tr('notProvided'),
                      style: AppTextConstants.bodyStyle(
                        context,
                      ).copyWith(color: AppColors.accent, fontSize: 13),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(String title, {Widget? trailing}) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(28, 22, 28, 12),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              textAlign: TextAlign.end,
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
    Color backgroundColor = Colors.white,
  }) {
    return Expanded(
      child: Container(
        constraints: const BoxConstraints(minHeight: 80),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
        decoration: BoxDecoration(
          color: backgroundColor,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: AppColors.stroke.withValues(alpha: 0.22)),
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
            footnote: context.tr('repliesCompletedToday'),
          ),
          const SizedBox(width: 9),
          _statCard(
            label: context.tr('awaitingResponse'),
            value: '6',
            color: Colors.red.shade700,
            footnote: context.tr('requiresResponse'),
            backgroundColor: const Color(0xFFF9EDED),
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

  late final AuthSessionStorage _sessionStorage;

  @override
  void initState() {
    super.initState();
    _initializeSocket();
  }

  Future<void> _initializeSocket() async {
    _sessionStorage = SecureAuthSessionStorage();

    try {
      final accessToken = await _sessionStorage.readAccessToken();

      if (!mounted || accessToken == null || accessToken.isEmpty) {
        debugPrint('No access token found.');
        return;
      }

      await SocketService.instance.connect(accessToken);

      if (!mounted) return;

      SocketService.instance.listenForNewRequests((request) {
        if (!mounted) return;

        debugPrint('Request ID: ${request['id']}');
        debugPrint('Medicine: ${request['name']}');
        unawaited(_showNewRequestDialog(request));
      });
    } catch (error) {
      debugPrint('Socket initialization error: $error');
    }
  }

  Future<void> _showNewRequestDialog(Map<String, dynamic> request) async {
    final requestId = request['id']?.toString().trim() ?? '';
    final medicineName = request['name']?.toString().trim() ?? '';
    final imageUrl = request['image']?.toString().trim() ?? '';

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(context.tr('requestStatusNew')),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '${context.tr('requestId')}: $requestId',
                textAlign: TextAlign.end,
              ),
              const SizedBox(height: 8),
              Text(
                '${context.tr('medicineName')}: ${medicineName.isEmpty ? context.tr('notProvided') : medicineName}',
                textAlign: TextAlign.end,
              ),
              if (imageUrl.isNotEmpty) ...[
                const SizedBox(height: 16),
                Image.network(
                  imageUrl,
                  height: 220,
                  fit: BoxFit.contain,
                  errorBuilder: (context, error, stackTrace) =>
                      const Icon(Icons.broken_image_outlined, size: 48),
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(context.tr('ok')),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    SocketService.instance.stopListeningForNewRequests();
    super.dispose();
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
        ],
      ),
    );
  }
}
