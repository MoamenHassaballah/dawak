import 'dart:async';

import 'package:dawak/navigation/app_route_observer.dart';
import 'package:dawak/network/one_signal_service.dart';
import 'package:dawak/network/realtime_service.dart';
import 'package:dawak/storage/auth_session_storage.dart';
import 'package:dawak/viewmodels/pharmacy_viewmodel.dart';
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
    this.viewModel,
  });

  final Stream<List<PharmacyRequest>>? requestStream;
  final PharmacyResponseHandler? onSubmitResponse;
  final ValueChanged<PharmacyRequest>? onMarkUnavailable;
  final PharmacyViewModel? viewModel;

  @override
  State<PharmacyMainRequestsPage> createState() =>
      _PharmacyMainRequestsPageState();
}

class _PharmacyMainRequestsPageState extends State<PharmacyMainRequestsPage>
    with RouteAware, WidgetsBindingObserver {
  final List<PharmacyRequest> _requests = [];
  late final PharmacyViewModel _pharmacyViewModel;
  late final bool _ownsViewModel;
  late final AuthSessionStorage _sessionStorage;
  late Future<PharmacyProfileResult> _profileFuture;
  final ValueNotifier<bool> _realtimeConnectionStatus = ValueNotifier(false);
  bool _isRetryingRealtime = false;
  bool _isLoadingRequests = false;
  bool _isRequestsRefreshPending = false;
  int _lastNotificationClickVersion = 0;
  ModalRoute<dynamic>? _observedRoute;
  bool _isRouteVisible = false;
  bool _isAppForeground = true;
  PharmacyRequestsInsights _insights = const PharmacyRequestsInsights();
  RealtimeService? _realtimeService;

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

  Widget _connectionBadge() {
    return ValueListenableBuilder<bool>(
      valueListenable: _realtimeConnectionStatus,
      builder: (context, isConnected, _) => DecoratedBox(
        decoration: BoxDecoration(
          color: isConnected
              ? const Color(0xFF289C7F)
              : Colors.red.shade700.withValues(alpha: 0.85),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                context.tr(
                  isConnected ? 'receivingRequests' : 'realtimeDisconnected',
                ),
                style: AppTextConstants.bodyStyle(
                  context,
                ).copyWith(color: Colors.white, fontSize: 12),
              ),
              const SizedBox(width: 6),
              Icon(
                Icons.circle,
                size: 8,
                color: isConnected ? const Color(0xFF83E4C6) : Colors.white,
              ),
              if (!isConnected) ...[
                const SizedBox(width: 4),
                TextButton.icon(
                  onPressed: _isRetryingRealtime ? null : _initializeRealtime,
                  icon: _isRetryingRealtime
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.refresh, size: 16),
                  label: Text(context.tr('retry')),
                  style: TextButton.styleFrom(
                    foregroundColor: Colors.white,
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _welcomeCard() {
    return FutureBuilder<PharmacyProfileResult>(
      future: _profileFuture,
      builder: (context, snapshot) {
        final profile = snapshot.data?.profile;
        final pharmacyName = profile?.name.trim();
        final pharmacyAddress = profile?.address.trim();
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
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _connectionBadge(),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.start,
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
                      pharmacyName?.isNotEmpty == true
                          ? pharmacyName!
                          : context.tr('notProvided'),
                      textAlign: TextAlign.start,
                      style: AppTextConstants.subheadingStyle(
                        context,
                      ).copyWith(color: Colors.white, fontSize: 17),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.location_on_outlined,
                          color: AppColors.accent,
                          size: 19,
                        ),
                        const SizedBox(width: 5),
                        Expanded(
                          child: Text(
                            pharmacyAddress?.isNotEmpty == true
                                ? pharmacyAddress!
                                : context.tr('notProvided'),
                            style: AppTextConstants.bodyStyle(
                              context,
                            ).copyWith(color: AppColors.accent, fontSize: 13),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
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
              textAlign: TextAlign.start,
              style: AppTextConstants.subheadingStyle(
                context,
              ).copyWith(color: AppColors.primary, fontSize: 19),
            ),
          ),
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
      child: SizedBox(
        height: 136,
        child: Container(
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
            value: '${_insights.total}',
            color: AppColors.primary,
          ),
          const SizedBox(width: 9),
          _statCard(
            label: context.tr('responsesSent'),
            value: '${_insights.responded}',
            color: AppColors.accent2,
            footnote: context.tr('repliesCompletedToday'),
          ),
          const SizedBox(width: 9),
          _statCard(
            label: context.tr('awaitingResponse'),
            value: '${_insights.waitingForReply}',
            color: Colors.red.shade700,
            footnote: context.tr('requiresResponse'),
            backgroundColor: const Color(0xFFF9EDED),
          ),
        ],
      ),
    );
  }

  Future<bool> _submitResponse(PharmacyRequestResponse response) async {
    final requestId = int.tryParse(response.request.id);
    if (requestId == null) {
      _showMessage(context.tr('requestResponseInvalidId'));
      return false;
    }

    final result = await _pharmacyViewModel.submitRequestResponse(
      requestId: requestId,
      price: response.price,
      amount: response.quantity,
      notes: response.patientNote?.trim() ?? '',
    );
    _logoutOneSignalIfSessionExpired(result.failure);
    if (!mounted) {
      return false;
    }
    if (!result.isSuccess) {
      final message = result.message?.trim();
      _showMessage(
        message?.isNotEmpty == true
            ? message!
            : context.tr('pharmacyResponseSendFailed'),
      );
      return false;
    }

    setState(() {
      final index = _requests.indexWhere(
        (request) => request.id == response.request.id,
      );
      if (index >= 0) {
        _requests[index] = _requests[index].copyWith(hasResponded: true);
      }
    });

    final message = result.message?.trim();
    _showMessage(
      message?.isNotEmpty == true
          ? message!
          : context.tr('pharmacyResponseSent'),
    );
    return true;
  }

  Future<void> _loadRequests() async {
    if (_isLoadingRequests) {
      _isRequestsRefreshPending = true;
      return;
    }
    setState(() => _isLoadingRequests = true);
    final result = await _pharmacyViewModel.getRequests(page: 1, limit: 10);
    if (!mounted) {
      return;
    }
    setState(() => _isLoadingRequests = false);
    _logoutOneSignalIfSessionExpired(result.failure);

    if (!result.isSuccess) {
      _showMessage(context.tr('requestsLoadFailed'));
    } else {
      final loadedRequests = result.requests
          .map(PharmacyRequest.fromResponse)
          .toList(growable: false);
      setState(() {
        _requests
          ..clear()
          ..addAll(loadedRequests);
        _insights = result.insights;
      });
    }

    if (_isRequestsRefreshPending) {
      _isRequestsRefreshPending = false;
      unawaited(_loadRequests());
    }
  }

  void _removeRequest(PharmacyRequest request) {
    unawaited(_cancelRequest(request));
  }

  Future<void> _cancelRequest(PharmacyRequest request) async {
    final requestId = int.tryParse(request.id);
    if (requestId == null) {
      if (mounted) {
        _showMessage(context.tr('requestResponseInvalidId'));
      }
      return;
    }

    final result = await _pharmacyViewModel.cancelRequestResponse(
      requestId: requestId,
    );
    _logoutOneSignalIfSessionExpired(result.failure);
    if (!mounted) {
      return;
    }
    if (!result.isSuccess) {
      final message = result.message?.trim();
      _showMessage(
        message?.isNotEmpty == true
            ? message!
            : context.tr('pharmacyResponseSendFailed'),
      );
      return;
    }

    setState(() {
      _requests.removeWhere(
        (existingRequest) => existingRequest.id == request.id,
      );
    });
  }

  void _logoutOneSignalIfSessionExpired(PharmacyProfileFailure? failure) {
    if (failure == PharmacyProfileFailure.unauthorized ||
        failure == PharmacyProfileFailure.missingSession) {
      unawaited(OneSignalService.logout());
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _lastNotificationClickVersion =
        OneSignalService.notificationClickVersion.value;
    OneSignalService.notificationClickVersion.addListener(
      _handleNotificationClick,
    );
    _ownsViewModel = widget.viewModel == null;
    _pharmacyViewModel = widget.viewModel ?? PharmacyViewModel();
    _sessionStorage = SecureAuthSessionStorage();
    _profileFuture = _pharmacyViewModel.getProfile();
    _loadRequests();
    if (widget.requestStream == null) {
      _initializeRealtime();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route == _observedRoute) {
      return;
    }

    if (_observedRoute != null) {
      appRouteObserver.unsubscribe(this);
    }
    _observedRoute = route;
    _isRouteVisible = route?.isCurrent ?? false;
    if (route != null) {
      appRouteObserver.subscribe(this, route);
    }
    _updateHomePageVisibility();
  }

  @override
  void didPush() {
    _isRouteVisible = true;
    _updateHomePageVisibility();
  }

  @override
  void didPushNext() {
    _isRouteVisible = false;
    _updateHomePageVisibility();
  }

  @override
  void didPopNext() {
    _isRouteVisible = true;
    _updateHomePageVisibility();
  }

  @override
  void didPop() {
    _isRouteVisible = false;
    _updateHomePageVisibility();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _isAppForeground = state == AppLifecycleState.resumed;
    _updateHomePageVisibility();
  }

  void _updateHomePageVisibility() {
    OneSignalService.setHomePageVisibility(_isRouteVisible && _isAppForeground);
  }

  void _handleNotificationClick() {
    final clickVersion = OneSignalService.notificationClickVersion.value;
    if (clickVersion <= _lastNotificationClickVersion) {
      return;
    }
    _lastNotificationClickVersion = clickVersion;
    unawaited(_loadRequests());
  }

  Future<void> _initializeRealtime() async {
    if (_isRetryingRealtime) {
      return;
    }
    setState(() => _isRetryingRealtime = true);
    try {
      final pharmacyId = await _sessionStorage.readUserId();
      final accessToken = await _sessionStorage.readAccessToken();

      if (!mounted ||
          pharmacyId?.trim().isNotEmpty != true ||
          accessToken?.trim().isNotEmpty != true) {
        _realtimeConnectionStatus.value = false;
        return;
      }

      final realtimeService = _realtimeService ??= RealtimeService(
        connectionStatus: _realtimeConnectionStatus,
      );
      await realtimeService.listenToRequestsAndResponses(
        pharmacyId: pharmacyId!,
        accessToken: accessToken!,
        onNewRequest: _handleRealtimeRequest,
        onRequestUpdated: _handleRealtimeRequest,
        onNewResponse: (response) =>
            _handleRealtimeResponse(response, pharmacyId: pharmacyId),
        onResponseUpdated: (response) =>
            _handleRealtimeResponse(response, pharmacyId: pharmacyId),
      );
    } catch (error) {
      debugPrint('Realtime initialization error: $error');
      _realtimeConnectionStatus.value = false;
    } finally {
      _isRetryingRealtime = false;
      if (mounted) {
        setState(() {});
      }
    }
  }

  void _handleRealtimeRequest(Map<String, dynamic> request) {
    if (!mounted) {
      return;
    }
    final requestId = request['id']?.toString().trim() ?? '';
    if (requestId.isEmpty) {
      return;
    }

    final status = request['status']?.toString().toLowerCase();
    final normalizedRequest = PharmacyRequest.fromResponse(request);
    setState(() {
      _requests.removeWhere((item) => item.id == requestId);
      if (status == null || status == 'pending') {
        _requests.insert(0, normalizedRequest);
      }
    });
  }

  void _handleRealtimeResponse(
    Map<String, dynamic> response, {
    required String pharmacyId,
  }) {
    final responseData = response['response'] is Map
        ? Map<String, dynamic>.from(response['response'] as Map)
        : response;
    if (!mounted ||
        responseData['pharmacy_id']?.toString() != pharmacyId ||
        responseData['request_id'] == null) {
      return;
    }
    final requestId = responseData['request_id'].toString();
    setState(() {
      final index = _requests.indexWhere((request) => request.id == requestId);
      if (index >= 0) {
        _requests[index] = _requests[index].copyWith(hasResponded: true);
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    OneSignalService.notificationClickVersion.removeListener(
      _handleNotificationClick,
    );
    appRouteObserver.unsubscribe(this);
    OneSignalService.setHomePageVisibility(false);
    if (_ownsViewModel) {
      _pharmacyViewModel.dispose();
    }
    _realtimeService?.stopListening();
    _realtimeConnectionStatus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: _loadRequests,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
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
              onSubmitResponse: widget.onSubmitResponse ?? _submitResponse,
              onMarkUnavailable: widget.onMarkUnavailable ?? _removeRequest,
              unrespondedOnly: true,
            ),
          ],
        ),
      ),
    );
  }
}
