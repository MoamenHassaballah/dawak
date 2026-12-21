import 'dart:async';

import 'package:dawak/network/one_signal_service.dart';
import 'package:dawak/network/realtime_service.dart';
import 'package:dawak/storage/auth_session_storage.dart';
import 'package:dawak/viewmodels/patient_requests_repository.dart';
import 'package:dawak/views/patient/patient_request_details_page.dart';
import 'package:dawak/views/views_constants/app_colors.dart';
import 'package:dawak/views/views_constants/app_text_constants.dart';
import 'package:dawak/views/widgets/app_text.dart';
import 'package:dawak/views/widgets/patient_request_widget.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

class PatientRequestsHistoryPage extends StatefulWidget {
  const PatientRequestsHistoryPage({
    super.key,
    this.requestsRepository,
    this.responseStream,
    this.sessionStorage,
    this.onRequestSelected,
    this.showTitle = true,
  });

  final PatientRequestsRepository? requestsRepository;
  final Stream<Map<String, dynamic>>? responseStream;
  final AuthSessionStorage? sessionStorage;
  final ValueChanged<Map<String, dynamic>>? onRequestSelected;
  final bool showTitle;

  @override
  State<PatientRequestsHistoryPage> createState() =>
      _PatientRequestsHistoryPageState();
}

class _PatientRequestsHistoryPageState
    extends State<PatientRequestsHistoryPage> {
  final List<Map<String, dynamic>> _requests = [];
  final ScrollController _scrollController = ScrollController();
  late final PatientRequestsRepository _requestsRepository;
  late final bool _ownsRequestsRepository;
  late final AuthSessionStorage _sessionStorage;
  StreamSubscription<Map<String, dynamic>>? _responseSubscription;
  RealtimeService? _realtimeService;

  int _currentPage = 0;
  int _requestGeneration = 0;
  bool _hasNextPage = true;
  bool _isLoadingInitial = true;
  bool _isLoadingMore = false;
  PatientRequestsFailure? _initialFailure;
  PatientRequestsFailure? _loadMoreFailure;

  @override
  void initState() {
    super.initState();
    _ownsRequestsRepository = widget.requestsRepository == null;
    _sessionStorage = widget.sessionStorage ?? SecureAuthSessionStorage();
    _requestsRepository =
        widget.requestsRepository ??
        PatientRequestsRepository(sessionStorage: _sessionStorage);
    _scrollController.addListener(_handleScroll);
    if (widget.responseStream != null) {
      _responseSubscription = widget.responseStream!.listen(_handleNewResponse);
    } else {
      _initializeRealtime();
    }
    _loadPage(reset: true);
  }

  @override
  void dispose() {
    _scrollController
      ..removeListener(_handleScroll)
      ..dispose();
    final responseSubscription = _responseSubscription;
    if (responseSubscription != null) {
      unawaited(responseSubscription.cancel());
    }
    _realtimeService?.stopListening();
    if (_ownsRequestsRepository) {
      _requestsRepository.dispose();
    }
    super.dispose();
  }

  Future<void> _initializeRealtime() async {
    try {
      final patientId = await _sessionStorage.readUserId();
      final accessToken = await _sessionStorage.readAccessToken();
      if (!mounted ||
          patientId?.trim().isNotEmpty != true ||
          accessToken?.trim().isNotEmpty != true) {
        return;
      }

      final realtimeService = _realtimeService ??= RealtimeService();
      await realtimeService.listenToRequestsAndResponses(
        pharmacyId: patientId!,
        accessToken: accessToken!,
        onNewRequest: (request) =>
            _handleRealtimeRequest(request, patientId: patientId),
        onRequestUpdated: (request) =>
            _handleRealtimeRequest(request, patientId: patientId),
        onNewResponse: _handleNewResponse,
        onResponseUpdated: _handleResponseUpdated,
      );
    } catch (error) {
      debugPrint('Patient requests realtime initialization error: $error');
    }
  }

  void _handleRealtimeRequest(
    Map<String, dynamic> request, {
    required String patientId,
  }) {
    if (!mounted ||
        request['patient_id']?.toString() != patientId ||
        request['id'] == null) {
      return;
    }

    final requestId = request['id'].toString();
    final existingIndex = _requests.indexWhere(
      (item) => item['id']?.toString() == requestId,
    );
    final existingResponses = existingIndex >= 0
        ? _responsesForRequest(_requests[existingIndex])
        : <Map<String, dynamic>>[];
    final normalizedRequest = <String, dynamic>{
      ...request,
      'responses': existingResponses,
    };
    setState(() {
      if (existingIndex >= 0) {
        _requests[existingIndex] = normalizedRequest;
      } else {
        _requests.insert(0, normalizedRequest);
      }
    });
  }

  void _handleScroll() {
    if (_scrollController.hasClients &&
        _scrollController.position.extentAfter < 240) {
      _loadPage(reset: false);
    }
  }

  Future<void> _loadPage({required bool reset}) async {
    if (!reset && (_isLoadingInitial || _isLoadingMore || !_hasNextPage)) {
      return;
    }
    final generation = reset ? ++_requestGeneration : _requestGeneration;
    final page = reset ? 1 : _currentPage + 1;
    setState(() {
      if (reset) {
        _requests.clear();
        _currentPage = 0;
        _hasNextPage = true;
        _initialFailure = null;
        _loadMoreFailure = null;
        _isLoadingInitial = true;
        _isLoadingMore = false;
      } else {
        _loadMoreFailure = null;
        _isLoadingMore = true;
      }
    });

    final result = await _requestsRepository.getRequests(
      page: page,
      today: false,
    );
    if (result.failure == PatientRequestsFailure.unauthorized ||
        result.failure == PatientRequestsFailure.missingSession) {
      unawaited(OneSignalService.logout());
    }
    if (!mounted || generation != _requestGeneration) {
      return;
    }
    setState(() {
      _isLoadingInitial = false;
      _isLoadingMore = false;
      if (!result.isSuccess) {
        if (page == 1) {
          _initialFailure = result.failure;
        } else {
          _loadMoreFailure = result.failure;
        }
        return;
      }

      final knownIds = _requests
          .map((request) => request['id'].toString())
          .toSet();
      for (final request in result.requests) {
        if (knownIds.add(request['id'].toString())) {
          _requests.add(request);
        }
      }
      _currentPage = result.page;
      _hasNextPage = result.hasNextPage;
      _initialFailure = null;
      _loadMoreFailure = null;
    });
  }

  void _handleNewResponse(Map<String, dynamic> event) {
    _handleResponseEvent(event, replaceExisting: false);
  }

  void _handleResponseUpdated(Map<String, dynamic> event) {
    _handleResponseEvent(event, replaceExisting: true);
  }

  void _handleResponseEvent(
    Map<String, dynamic> event, {
    required bool replaceExisting,
  }) {
    if (!mounted) {
      return;
    }
    final responseValue = event['response'];
    final response = responseValue is Map
        ? Map<String, dynamic>.from(responseValue)
        : event;
    if (response['id']?.toString().trim().isNotEmpty != true) {
      return;
    }
    final requestId = response['request_id'] ?? event['request_id'];
    if (requestId == null) {
      return;
    }
    final pharmacyValue = event['pharmacy'] ?? response['pharmacy'];
    final normalizedResponse = <String, dynamic>{
      ...response,
      'request_id': requestId,
      if (pharmacyValue is Map)
        'pharmacy': Map<String, dynamic>.from(pharmacyValue),
    };

    Map<String, dynamic>? request;
    for (final item in _requests) {
      if (item['id']?.toString() == requestId.toString()) {
        request = item;
        break;
      }
    }
    if (request != null) {
      final matchedRequest = request;
      final responses = _responsesForRequest(matchedRequest);
      final existingIndex = responses.indexWhere(
        (item) => item['id']?.toString() == normalizedResponse['id'].toString(),
      );
      if (existingIndex >= 0 && !replaceExisting) {
        return;
      }
      setState(() {
        if (existingIndex >= 0) {
          responses[existingIndex] = normalizedResponse;
        } else {
          responses.insert(0, normalizedResponse);
        }
        matchedRequest['responses'] = responses;
      });
    }
  }

  List<Map<String, dynamic>> _responsesForRequest(
    Map<String, dynamic> request,
  ) {
    final value = request['responses'];
    if (value is! List) {
      return [];
    }
    return value
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  int _responseCount(Map<String, dynamic> request, {required bool available}) {
    return _responsesForRequest(
      request,
    ).where((response) => response['status'] == available).length;
  }

  String _failureMessage(
    BuildContext context,
    PatientRequestsFailure? failure,
  ) {
    return switch (failure) {
      PatientRequestsFailure.missingSession ||
      PatientRequestsFailure.storage => context.tr('profileSessionError'),
      PatientRequestsFailure.connection => context.tr('profileConnectionError'),
      PatientRequestsFailure.unauthorized => context.tr(
        'profileUnauthorizedError',
      ),
      PatientRequestsFailure.forbidden => context.tr('profileForbiddenError'),
      PatientRequestsFailure.invalidResponse => context.tr(
        'patientRequestsInvalidResponse',
      ),
      _ => context.tr('patientRequestsLoadFailed'),
    };
  }

  String _dateLabel(BuildContext context, Object? rawDate) {
    final date = DateTime.tryParse(rawDate?.toString() ?? '')?.toLocal();
    if (date == null) {
      return context.tr('todayOrderDate');
    }
    final localizations = MaterialLocalizations.of(context);
    return '${localizations.formatMediumDate(date)} · '
        '${localizations.formatTimeOfDay(TimeOfDay.fromDateTime(date))}';
  }

  Future<void> _openRequestDetails(Map<String, dynamic> request) async {
    final onRequestSelected = widget.onRequestSelected;
    if (onRequestSelected != null) {
      onRequestSelected(Map<String, dynamic>.from(request));
      return;
    }
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => PatientRequestDetailsPage(
          request: Map<String, dynamic>.from(request),
          responses: _responsesForRequest(request),
        ),
      ),
    );
  }

  Widget _errorState(
    BuildContext context,
    PatientRequestsFailure? failure, {
    required VoidCallback onRetry,
  }) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            _failureMessage(context, failure),
            textAlign: TextAlign.center,
            style: AppTextConstants.bodyStyle(
              context,
            ).copyWith(color: AppColors.grey),
          ),
          TextButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh),
            label: Text(context.tr('retry')),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.showTitle) ...[
            AppText(
              text: 'requestsHistory',
              style: AppTextConstants.headingStyle(
                context,
              ).copyWith(fontSize: 24),
            ),
            const SizedBox(height: 16),
          ],
          Expanded(
            child: _isLoadingInitial && _requests.isEmpty
                ? const Center(child: CircularProgressIndicator())
                : _initialFailure != null && _requests.isEmpty
                ? _errorState(
                    context,
                    _initialFailure,
                    onRetry: () => _loadPage(reset: true),
                  )
                : _requests.isEmpty
                ? Center(
                    child: Text(
                      context.tr('noRecentOrders'),
                      style: AppTextConstants.bodyStyle(
                        context,
                      ).copyWith(color: AppColors.grey),
                    ),
                  )
                : RefreshIndicator(
                    onRefresh: () => _loadPage(reset: true),
                    child: ListView.builder(
                      controller: _scrollController,
                      physics: const AlwaysScrollableScrollPhysics(),
                      itemCount:
                          _requests.length +
                          (_isLoadingMore || _loadMoreFailure != null ? 1 : 0),
                      itemBuilder: (context, index) {
                        if (index >= _requests.length) {
                          if (_loadMoreFailure != null) {
                            return SizedBox(
                              height: 110,
                              child: _errorState(
                                context,
                                _loadMoreFailure,
                                onRetry: () => _loadPage(reset: false),
                              ),
                            );
                          }
                          return const Padding(
                            padding: EdgeInsets.all(16),
                            child: Center(child: CircularProgressIndicator()),
                          );
                        }

                        final request = _requests[index];
                        return PatientRequestWidget(
                          key: ValueKey('history-request-${request['id']}'),
                          name: request['name']?.toString() ?? '',
                          date: _dateLabel(context, request['created_at']),
                          acceptedCount: _responseCount(
                            request,
                            available: true,
                          ),
                          rejectedCount: _responseCount(
                            request,
                            available: false,
                          ),
                          isActive:
                              request['status'] == 'pending' ||
                              request['status'] == 'active',
                          status: request['status']?.toString(),
                          translateName: false,
                          translateDate: false,
                          onTap: () => _openRequestDetails(request),
                        );
                      },
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
