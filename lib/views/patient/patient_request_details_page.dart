import 'dart:async';

import 'package:dawak/network/realtime_service.dart';
import 'package:dawak/storage/auth_session_storage.dart';
import 'package:dawak/viewmodels/patient_requests_repository.dart';
import 'package:dawak/views/views_constants/app_colors.dart';
import 'package:dawak/views/views_constants/app_text_constants.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

class PatientRequestDetailsPage extends StatefulWidget {
  const PatientRequestDetailsPage({
    super.key,
    required this.request,
    required this.responses,
    this.responseStream,
    this.requestsRepository,
    this.sessionStorage,
  });

  final Map<String, dynamic> request;
  final List<Map<String, dynamic>> responses;
  final Stream<Map<String, dynamic>>? responseStream;
  final PatientRequestsRepository? requestsRepository;
  final AuthSessionStorage? sessionStorage;

  @override
  State<PatientRequestDetailsPage> createState() =>
      _PatientRequestDetailsPageState();
}

class _PatientRequestDetailsPageState extends State<PatientRequestDetailsPage> {
  StreamSubscription<Map<String, dynamic>>? _responseSubscription;
  PatientRequestsRepository? _requestsRepository;
  bool _ownsRequestsRepository = false;
  late final AuthSessionStorage _sessionStorage;
  RealtimeService? _realtimeService;
  late final List<Map<String, dynamic>> _responses;
  int _refreshGeneration = 0;
  _ResponseFilter _filter = _ResponseFilter.all;

  @override
  void initState() {
    super.initState();
    _responses = widget.responses
        .map((response) => Map<String, dynamic>.from(response))
        .toList();
    if (widget.responseStream != null) {
      _responseSubscription = widget.responseStream!.listen(_handleNewResponse);
    } else {
      _sessionStorage = widget.sessionStorage ?? SecureAuthSessionStorage();
      _ownsRequestsRepository = widget.requestsRepository == null;
      _requestsRepository =
          widget.requestsRepository ??
          PatientRequestsRepository(sessionStorage: _sessionStorage);
      _initializeRealtime();
    }

    _refreshResponsesFromApi();
  }

  @override
  void dispose() {
    final responseSubscription = _responseSubscription;
    if (responseSubscription != null) {
      unawaited(responseSubscription.cancel());
    }
    _realtimeService?.stopListening();
    if (_ownsRequestsRepository) {
      _requestsRepository?.dispose();
    }
    super.dispose();
  }

  void _handleNewResponse(Map<String, dynamic> event) {
    _handleResponseEvent(event, replaceExisting: false);
  }

  void _handleResponseEvent(
    Map<String, dynamic> event, {
    required bool replaceExisting,
  }) {
    final responseValue = event['response'];
    final response = responseValue is Map
        ? Map<String, dynamic>.from(responseValue)
        : Map<String, dynamic>.from(event);
    final eventRequestId = response['request_id'] ?? event['request_id'];
    if (eventRequestId?.toString() != widget.request['id']?.toString()) {
      return;
    }

    final responseId = response['id']?.toString().trim();
    if (responseId == null || responseId.isEmpty) {
      return;
    }

    final existingIndex = _responses.indexWhere(
      (item) => item['id']?.toString() == responseId,
    );
    if (existingIndex >= 0 && !replaceExisting) {
      return;
    }

    final pharmacyValue = event['pharmacy'] ?? response['pharmacy'];
    setState(() {
      final normalizedResponse = {
        ...response,
        'request_id': eventRequestId,
        if (pharmacyValue is Map)
          'pharmacy': Map<String, dynamic>.from(pharmacyValue),
      };
      if (existingIndex >= 0) {
        _responses[existingIndex] = normalizedResponse;
      } else {
        _responses.insert(0, normalizedResponse);
      }
    });
    if (widget.responseStream == null) {
      unawaited(_refreshResponsesFromApi());
    }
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
        onNewRequest: (_) {},
        onRequestUpdated: (_) {},
        onNewResponse: _handleRealtimeResponse,
        onResponseUpdated: _handleRealtimeResponse,
      );
    } catch (error) {
      debugPrint('Request details realtime initialization error: $error');
    }
  }

  void _handleRealtimeResponse(Map<String, dynamic> event) {
    final responseValue = event['response'];
    final response = responseValue is Map
        ? Map<String, dynamic>.from(responseValue)
        : Map<String, dynamic>.from(event);
    final requestId = response['request_id'] ?? event['request_id'];
    if (requestId?.toString() != widget.request['id']?.toString()) {
      return;
    }
    unawaited(_refreshResponsesFromApi());
  }

  Future<void> _refreshResponsesFromApi() async {
    final requestsRepository = _requestsRepository;
    if (requestsRepository == null) {
      return;
    }
    final generation = ++_refreshGeneration;
    final result = await requestsRepository.getRequests(
      page: 1,
      today: false,
      limit: 100,
    );
    if (!mounted || generation != _refreshGeneration || !result.isSuccess) {
      return;
    }

    final requestId = widget.request['id']?.toString();
    Map<String, dynamic>? request;
    for (final item in result.requests) {
      if (item['id']?.toString() == requestId) {
        request = item;
        break;
      }
    }
    final responses = request?['responses'];
    if (responses is! List) {
      return;
    }

    final refreshedResponses = responses
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
    setState(() {
      _responses
        ..clear()
        ..addAll(refreshedResponses);
    });
  }

  List<Map<String, dynamic>> get _visibleResponses => switch (_filter) {
    _ResponseFilter.all => _responses,
    _ResponseFilter.available =>
      _responses.where((response) => response['status'] == true).toList(),
    _ResponseFilter.unavailable =>
      _responses.where((response) => response['status'] == false).toList(),
  };

  String _dateLabel(BuildContext context, Object? rawDate) {
    final date = DateTime.tryParse(rawDate?.toString() ?? '')?.toLocal();
    if (date == null) {
      return context.tr('todayOrderDate');
    }
    return MaterialLocalizations.of(context).formatMediumDate(date);
  }

  String _displayValue(BuildContext context, Object? value) {
    final text = value?.toString().trim();
    return text?.isNotEmpty == true ? text! : context.tr('notProvided');
  }

  Future<void> _launchContact(Uri uri) async {
    final launched = await launchUrl(uri);
    if (!launched && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.tr('externalActionFailed'))),
      );
    }
  }

  Widget _requestSummary(BuildContext context) {
    final requestName = _displayValue(context, widget.request['name']);
    final requestStatus = widget.request['status']?.toString().toLowerCase();
    final isActive =
        requestStatus == null ||
        requestStatus == 'pending' ||
        requestStatus == 'active';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: const Color(0xFF00475D),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xFF50B99B),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              context.tr(isActive ? 'orderAwaiting' : 'orderCompleted'),
              style: AppTextConstants.bodyStyle(
                context,
              ).copyWith(color: Colors.white, fontSize: 11),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  requestName,
                  textAlign: TextAlign.start,
                  style: AppTextConstants.subheadingStyle(
                    context,
                  ).copyWith(color: Colors.white, fontSize: 16),
                ),
                const SizedBox(height: 5),
                Text(
                  _dateLabel(context, widget.request['created_at']),
                  style: AppTextConstants.bodyStyle(
                    context,
                  ).copyWith(color: Colors.white70, fontSize: 11),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          const Icon(Icons.medication_outlined, color: Colors.white, size: 22),
        ],
      ),
    );
  }

  Widget _filterChip(
    BuildContext context, {
    required _ResponseFilter filter,
    required String label,
    required int count,
  }) {
    final selected = _filter == filter;
    return ChoiceChip(
      label: Text('$label ($count)'),
      selected: selected,
      onSelected: (_) => setState(() => _filter = filter),
      labelStyle: AppTextConstants.bodyStyle(
        context,
      ).copyWith(color: selected ? Colors.white : AppColors.grey, fontSize: 11),
      selectedColor: AppColors.primary,
      backgroundColor: Colors.white,
      side: BorderSide(color: selected ? AppColors.primary : AppColors.stroke),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      showCheckmark: false,
      visualDensity: VisualDensity.compact,
    );
  }

  Widget _responseCard(BuildContext context, Map<String, dynamic> response) {
    final pharmacy = response['pharmacy'] is Map
        ? Map<String, dynamic>.from(response['pharmacy'] as Map)
        : <String, dynamic>{};
    final isAvailable = response['status'] == true;
    final alternative =
        response['alternative_medicine'] ?? response['alternativeMedicine'];
    final phone = pharmacy['phone']?.toString().trim();
    final image = pharmacy['image']?.toString().trim();
    final address = pharmacy['address']?.toString().trim();
    final latitude = pharmacy['latitude'];
    final longitude = pharmacy['longitude'];
    final hasLocation =
        (latitude is num && longitude is num) || (address?.isNotEmpty == true);
    final pharmacyIcon = Icon(
      Icons.local_pharmacy_outlined,
      color: AppColors.primary,
    );

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.stroke.withValues(alpha: 0.6)),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.04),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 21,
                backgroundColor: AppColors.background,
                child: image != null && image.isNotEmpty
                    ? ClipOval(
                        child: Image.network(
                          image,
                          width: 42,
                          height: 42,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => pharmacyIcon,
                        ),
                      )
                    : pharmacyIcon,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _displayValue(context, pharmacy['name']),
                  textAlign: TextAlign.start,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextConstants.subheadingStyle(
                    context,
                  ).copyWith(color: AppColors.primary, fontSize: 16),
                ),
              ),
              const SizedBox(width: 8),

              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(
                  color: isAvailable
                      ? const Color(0xFFD0F8EC)
                      : const Color(0xFFFFEEEE),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Text(
                  context.tr(
                    isAvailable
                        ? 'responseStatusAvailable'
                        : 'responseStatusUnavailable',
                  ),
                  style: AppTextConstants.bodyStyle(context).copyWith(
                    color: isAvailable
                        ? const Color(0xFF007A61)
                        : Colors.red.shade700,
                    fontSize: 11,
                  ),
                ),
              ),
            ],
          ),
          if (address?.isNotEmpty == true) ...[
            const SizedBox(height: 4),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: Text(
                address!,
                style: AppTextConstants.bodyStyle(
                  context,
                ).copyWith(color: AppColors.grey, fontSize: 11),
              ),
            ),
          ],
          if (isAvailable) ...[
            const Divider(height: 20),
            _responseDetailRow(
              context,
              label: context.tr('responseAmount'),
              value: _displayValue(context, response['amount']),
              suffix: context.tr('numberOfPacks'),
            ),
            const Divider(height: 18),
            _responseDetailRow(
              context,
              label: context.tr('responsePrice'),
              value: _displayValue(context, response['price']),
              suffix: 'ج.م',
            ),
            if (alternative is String && alternative.trim().isNotEmpty) ...[
              const Divider(height: 18),
              _responseDetailRow(
                context,
                label: context.tr('responseAlternative'),
                value: alternative,
              ),
            ],
          ],
          if (response['notes'] != null) ...[
            const Divider(height: 18),
            Text(
              '${context.tr('responseNotes')}: ${response['notes']}',
              textAlign: TextAlign.start,
              style: AppTextConstants.bodyStyle(
                context,
              ).copyWith(color: AppColors.primary, fontSize: 12),
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: hasLocation
                      ? () {
                          final query = latitude is num && longitude is num
                              ? '${latitude.toString()},${longitude.toString()}'
                              : address!;
                          unawaited(
                            _launchContact(
                              Uri.https('www.google.com', '/maps/search/', {
                                'api': '1',
                                'query': query,
                              }),
                            ),
                          );
                        }
                      : null,
                  icon: const Icon(Icons.map_outlined, size: 17),
                  label: Text(context.tr('showLocation')),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.primary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: phone?.isNotEmpty == true
                      ? () => unawaited(
                          _launchContact(Uri(scheme: 'tel', path: phone)),
                        )
                      : null,
                  icon: const Icon(Icons.call_outlined, size: 17),
                  label: Text(context.tr('callPharmacy')),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.primary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _responseDetailRow(
    BuildContext context, {
    required String label,
    required String value,
    String? suffix,
  }) {
    return Row(
      children: [
        Text(
          label,
          style: AppTextConstants.bodyStyle(
            context,
          ).copyWith(color: AppColors.primary, fontSize: 12),
        ),

        const Spacer(),
        Text(
          value,
          style: AppTextConstants.subheadingStyle(
            context,
          ).copyWith(color: AppColors.primary, fontSize: 14),
        ),
        if (suffix != null) ...[
          const SizedBox(width: 4),
          Text(
            suffix,
            style: AppTextConstants.bodyStyle(
              context,
            ).copyWith(color: AppColors.grey, fontSize: 11),
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final availableCount = _responses
        .where((response) => response['status'] == true)
        .length;
    final unavailableCount = _responses
        .where((response) => response['status'] == false)
        .length;
    final visibleResponses = _visibleResponses;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _refreshResponsesFromApi,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.arrow_back),
                      color: AppColors.primary,
                      tooltip: context.tr('back'),
                    ),
                    Text(
                      context.tr('requestDetailsTitle'),
                      style: AppTextConstants.headingStyle(
                        context,
                      ).copyWith(color: AppColors.primary, fontSize: 22),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                _requestSummary(context),
                const SizedBox(height: 22),
                Text(
                  context.tr(
                    'pharmacyRepliesCount',
                    namedArgs: {'count': '${_responses.length}'},
                  ),
                  textAlign: TextAlign.start,
                  style: AppTextConstants.subheadingStyle(
                    context,
                  ).copyWith(color: AppColors.primary, fontSize: 17),
                ),
                const SizedBox(height: 10),
                Wrap(
                  alignment: WrapAlignment.start,
                  spacing: 7,
                  children: [
                    _filterChip(
                      context,
                      filter: _ResponseFilter.all,
                      label: context.tr('allResponses'),
                      count: _responses.length,
                    ),
                    _filterChip(
                      context,
                      filter: _ResponseFilter.available,
                      label: context.tr('availableResponses'),
                      count: availableCount,
                    ),
                    _filterChip(
                      context,
                      filter: _ResponseFilter.unavailable,
                      label: context.tr('unavailableResponses'),
                      count: unavailableCount,
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (visibleResponses.isEmpty)
                  Container(
                    margin: const EdgeInsets.only(top: 4),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 36,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.primary.withValues(alpha: 0.04),
                          blurRadius: 6,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Column(
                      children: [
                        Container(
                          width: 68,
                          height: 68,
                          decoration: const BoxDecoration(
                            color: Color(0xFFD0F8EC),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.hourglass_empty,
                            color: Color(0xFF007A61),
                            size: 30,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          context.tr('waitingForPharmacyResponses'),
                          style: AppTextConstants.subheadingStyle(
                            context,
                          ).copyWith(color: AppColors.primary, fontSize: 16),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          context.tr('waitingForPharmacyResponsesDescription'),
                          textAlign: TextAlign.center,
                          style: AppTextConstants.bodyStyle(
                            context,
                          ).copyWith(color: AppColors.grey, fontSize: 12),
                        ),
                      ],
                    ),
                  )
                else
                  for (final response in visibleResponses) ...[
                    _responseCard(context, response),
                    const SizedBox(height: 10),
                  ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

enum _ResponseFilter { all, available, unavailable }
