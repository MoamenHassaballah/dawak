import 'dart:async';
import 'dart:io';

import 'package:dawak/models/patient_profile.dart';
import 'package:dawak/navigation/app_route_observer.dart';
import 'package:dawak/network/one_signal_service.dart';
import 'package:dawak/network/realtime_service.dart';
import 'package:dawak/storage/auth_session_storage.dart';
import 'package:dawak/viewmodels/patient_viewmodel.dart';
import 'package:dawak/viewmodels/patient_requests_repository.dart';
import 'package:dawak/viewmodels/medicine_database_viewmodel.dart';
import 'package:dawak/views/patient/patient_pharmacies_page.dart';
import 'package:dawak/views/patient/patient_request_details_page.dart';
import 'package:dawak/views/patient/patient_reorder_page.dart';
import 'package:dawak/views/patient/patient_requests_history_page.dart';
import 'package:dawak/views/views_constants/app_colors.dart';
import 'package:dawak/views/views_constants/app_text_constants.dart';
import 'package:dawak/views/widgets/app_text.dart';
import 'package:dawak/views/widgets/patient_request_widget.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

class PatientRequestPage extends StatefulWidget {
  const PatientRequestPage({
    super.key,
    this.viewModel,
    this.requestsRepository,
    this.medicineDatabaseViewModel,
    this.responseStream,
    this.sessionStorage,
    this.onOpenPharmacies,
    this.onOpenRequestsHistory,
  });

  final PatientViewModel? viewModel;
  final PatientRequestsRepository? requestsRepository;
  final MedicineDatabaseViewModel? medicineDatabaseViewModel;
  final Stream<Map<String, dynamic>>? responseStream;
  final AuthSessionStorage? sessionStorage;
  final VoidCallback? onOpenPharmacies;
  final VoidCallback? onOpenRequestsHistory;

  @override
  State<PatientRequestPage> createState() => _PatientRequestPageState();
}

class _PatientRequestPageState extends State<PatientRequestPage>
    with SingleTickerProviderStateMixin, RouteAware, WidgetsBindingObserver {
  late final PatientViewModel _patientViewModel;
  late final bool _ownsViewModel;
  late final PatientRequestsRepository _requestsRepository;
  late final bool _ownsRequestsRepository;
  late final MedicineDatabaseViewModel _medicineDatabaseViewModel;
  late final bool _ownsMedicineDatabaseViewModel;
  late Future<PatientProfileResult> _profileFuture;
  late final AuthSessionStorage _sessionStorage;
  final List<Map<String, dynamic>> _requests = [];
  final ImagePicker _imagePicker = ImagePicker();
  final Geocoding _geocoding = Geocoding();
  late final AnimationController _connectedDotController;
  late final Animation<double> _connectedDotOpacity;
  StreamSubscription<Map<String, dynamic>>? _responseSubscription;
  final ValueNotifier<bool> _realtimeConnectionStatus = ValueNotifier(false);
  bool _isRetryingRealtime = false;
  bool _isLoadingRequests = true;
  int _requestLoadGeneration = 0;
  int _lastNotificationClickVersion = 0;
  PatientRequestsFailure? _requestLoadFailure;
  ModalRoute<dynamic>? _observedRoute;
  bool _isRouteVisible = false;
  bool _isAppForeground = true;
  PatientProfile? _cachedProfile;

  RealtimeService? _realtimeService;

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
    _patientViewModel = widget.viewModel ?? PatientViewModel();
    _profileFuture = _loadProfileAndCacheLocation();
    _sessionStorage = widget.sessionStorage ?? SecureAuthSessionStorage();
    _connectedDotController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 650),
      value: 1,
    );
    _connectedDotOpacity = Tween<double>(begin: 0.25, end: 1).animate(
      CurvedAnimation(parent: _connectedDotController, curve: Curves.easeInOut),
    );
    _realtimeConnectionStatus.addListener(_updateConnectedDotAnimation);
    _ownsRequestsRepository = widget.requestsRepository == null;
    _requestsRepository =
        widget.requestsRepository ??
        PatientRequestsRepository(sessionStorage: _sessionStorage);
    _ownsMedicineDatabaseViewModel = widget.medicineDatabaseViewModel == null;
    _medicineDatabaseViewModel =
        widget.medicineDatabaseViewModel ?? MedicineDatabaseViewModel();
    _loadTodayRequests();
    if (widget.responseStream != null) {
      _responseSubscription = widget.responseStream!.listen(_handleNewResponse);
    } else {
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
    unawaited(_loadTodayRequests());
  }

  Future<void> _initializeRealtime() async {
    if (_isRetryingRealtime) {
      return;
    }
    setState(() => _isRetryingRealtime = true);
    try {
      final patientId = await _sessionStorage.readUserId();
      final accessToken = await _sessionStorage.readAccessToken();
      if (!mounted ||
          patientId?.trim().isNotEmpty != true ||
          accessToken?.trim().isNotEmpty != true) {
        _realtimeConnectionStatus.value = false;
        return;
      }

      final realtimeService = _realtimeService ??= RealtimeService(
        connectionStatus: _realtimeConnectionStatus,
      );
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
      debugPrint('Realtime initialization error: $error');
      _realtimeConnectionStatus.value = false;
    } finally {
      _isRetryingRealtime = false;
      if (mounted) {
        setState(() {});
      }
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

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    OneSignalService.notificationClickVersion.removeListener(
      _handleNotificationClick,
    );
    appRouteObserver.unsubscribe(this);
    OneSignalService.setHomePageVisibility(false);
    _realtimeConnectionStatus.removeListener(_updateConnectedDotAnimation);
    _connectedDotController.dispose();
    if (_ownsViewModel) {
      _patientViewModel.dispose();
    }
    if (_ownsRequestsRepository) {
      _requestsRepository.dispose();
    }
    if (_ownsMedicineDatabaseViewModel) {
      unawaited(_medicineDatabaseViewModel.close());
    }
    final responseSubscription = _responseSubscription;
    if (responseSubscription != null) {
      unawaited(responseSubscription.cancel());
    }
    _realtimeService?.stopListening();
    _realtimeConnectionStatus.dispose();
    super.dispose();
  }

  Future<void> _loadTodayRequests() async {
    final generation = ++_requestLoadGeneration;
    if (mounted) {
      setState(() {
        _isLoadingRequests = true;
        _requestLoadFailure = null;
      });
    }

    final result = await _requestsRepository.getRequests(page: 1, today: true);
    if (result.failure == PatientRequestsFailure.unauthorized ||
        result.failure == PatientRequestsFailure.missingSession) {
      unawaited(OneSignalService.logout());
    }
    if (!mounted || generation != _requestLoadGeneration) {
      return;
    }
    setState(() {
      _isLoadingRequests = false;
      _requestLoadFailure = result.failure;
      if (result.isSuccess) {
        final latestRequests = result.requests;
        for (final latestRequest in latestRequests) {
          Map<String, dynamic>? existingRequest;
          for (final request in _requests) {
            if (request['id']?.toString() == latestRequest['id']?.toString()) {
              existingRequest = request;
              break;
            }
          }
          if (existingRequest == null) {
            continue;
          }

          final responses = _responsesForRequest(latestRequest);
          for (final existingResponse in _responsesForRequest(
            existingRequest,
          )) {
            final responseId = existingResponse['id']?.toString();
            final index = responseId?.isNotEmpty == true
                ? responses.indexWhere(
                    (response) => response['id']?.toString() == responseId,
                  )
                : -1;
            if (index >= 0) {
              responses[index] = existingResponse;
            } else {
              responses.insert(0, existingResponse);
            }
          }
          latestRequest['responses'] = responses;
        }
        _requests
          ..clear()
          ..addAll(latestRequests);
      }
    });
  }

  Future<void> _openCreateRequestDialog() async {
    if (!await _prepareLocationForRequest()) {
      return;
    }
    await _showCreateRequestSheet();
  }

  Future<void> _openReorder() async {
    final selectedRequest = await Navigator.of(context)
        .push<Map<String, dynamic>>(
          MaterialPageRoute<Map<String, dynamic>>(
            builder: (_) => PatientReorderPage(sessionStorage: _sessionStorage),
          ),
        );
    if (!mounted || selectedRequest == null) {
      return;
    }
    if (!await _prepareLocationForRequest()) {
      return;
    }
    await _showCreateRequestSheet(initialRequest: selectedRequest);
  }

  Future<void> _openPrescriptionRequest() async {
    if (!await _prepareLocationForRequest()) {
      return;
    }
    final source = await showDialog<ImageSource>(
      context: context,
      builder: (context) => AlertDialog(
        title: AppText(text: 'newPrescription'),
        content: AppText(text: 'selectPrescriptionImageSource'),
        actions: [
          TextButton.icon(
            onPressed: () => Navigator.of(context).pop(ImageSource.camera),
            icon: const Icon(Icons.photo_camera_outlined),
            label: AppText(text: 'takePhoto'),
          ),
          TextButton.icon(
            onPressed: () => Navigator.of(context).pop(ImageSource.gallery),
            icon: const Icon(Icons.photo_library_outlined),
            label: AppText(text: 'chooseFromGallery'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: AppText(text: 'cancel'),
          ),
        ],
      ),
    );
    if (!mounted || source == null) {
      return;
    }

    try {
      final image = await _imagePicker.pickImage(
        source: source,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
        requestFullMetadata: false,
      );
      if (image == null) {
        return;
      }

      final imageBytes = await image.readAsBytes();
      if (!mounted) {
        return;
      }
      await _showCreateRequestSheet(
        imageBytes: imageBytes,
        imageContentType: image.mimeType,
      );
    } on PlatformException {
      _showImageSelectionError();
    } on FileSystemException {
      _showImageSelectionError();
    }
  }

  Future<PatientProfileResult> _loadProfileAndCacheLocation() async {
    final result = await _patientViewModel.getProfile();
    if (result.isSuccess && result.profile != null) {
      _cachedProfile = result.profile;
      await _saveLocation(
        latitude: result.profile!.latitude,
        longitude: result.profile!.longitude,
        address: result.profile!.address,
      );
    }
    return result;
  }

  Future<bool> _prepareLocationForRequest() async {
    final savedLocation = await _readSavedLocation();
    var permission = await Geolocator.checkPermission();
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();

    if (!serviceEnabled ||
        permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      final choice = await _showLocationPermissionDialog(
        hasSavedLocation: savedLocation != null,
      );
      if (!mounted ||
          choice != _LocationChoice.grant && choice != _LocationChoice.saved) {
        return false;
      }
      if (choice == _LocationChoice.saved) {
        return true;
      }

      if (!serviceEnabled) {
        await Geolocator.openLocationSettings();
        if (!mounted) return false;
        _showLocationError('locationServiceDisabled');
        return false;
      }

      permission = await Geolocator.requestPermission();
      if (permission != LocationPermission.always &&
          permission != LocationPermission.whileInUse) {
        _showLocationError(
          permission == LocationPermission.deniedForever
              ? 'locationPermissionPermanentlyDenied'
              : 'locationPermissionDenied',
        );
        return false;
      }
    }

    try {
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      );
      return _syncLocationAndContinue(position, savedLocation: savedLocation);
    } on TimeoutException {
      _showLocationError('locationUnavailable');
      return savedLocation != null;
    } catch (_) {
      _showLocationError('locationUnavailable');
      return savedLocation != null;
    }
  }

  Future<_LocationChoice?> _showLocationPermissionDialog({
    required bool hasSavedLocation,
  }) {
    return showDialog<_LocationChoice>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        title: const AppText(text: 'locationPermissionTitle'),
        content: const AppText(text: 'locationPermissionMessage'),
        actions: [
          if (hasSavedLocation)
            TextButton(
              onPressed: () =>
                  Navigator.of(dialogContext).pop(_LocationChoice.saved),
              child: const AppText(text: 'useSavedLocation'),
            ),
          TextButton(
            onPressed: () =>
                Navigator.of(dialogContext).pop(_LocationChoice.cancel),
            child: const AppText(text: 'cancel'),
          ),
          ElevatedButton(
            onPressed: () =>
                Navigator.of(dialogContext).pop(_LocationChoice.grant),
            child: const AppText(text: 'grantLocationAccess'),
          ),
        ],
      ),
    );
  }

  Future<bool> _syncLocationAndContinue(
    Position position, {
    required _SavedLocation? savedLocation,
  }) async {
    final latitude = position.latitude;
    final longitude = position.longitude;
    final isSameLocation =
        savedLocation != null &&
        (savedLocation.latitude - latitude).abs() < 0.000001 &&
        (savedLocation.longitude - longitude).abs() < 0.000001;
    if (isSameLocation) {
      return true;
    }

    final profileResult = await _profileFuture;
    final profile = profileResult.profile ?? _cachedProfile;
    if (profile == null) {
      _showLocationError('profileLoadFailed');
      return false;
    }

    var address = profile.address ?? savedLocation?.address ?? '';
    try {
      final placemarks = await _geocoding.placemarkFromCoordinates(
        latitude,
        longitude,
      );
      if (placemarks.isNotEmpty) {
        final placemark = placemarks.first;
        final parts =
            <String?>[
                  placemark.name,
                  placemark.street,
                  placemark.subLocality,
                  placemark.locality,
                  placemark.subAdministrativeArea,
                  placemark.administrativeArea,
                  placemark.country,
                ]
                .whereType<String>()
                .map((part) => part.trim())
                .where((part) => part.isNotEmpty)
                .toList();
        if (parts.isNotEmpty) {
          address = parts.join(', ');
        }
      }
    } catch (_) {
      // Keep the profile/saved address if reverse geocoding is unavailable.
    }

    if (!mounted) return false;
    _showLocationLoadingDialog();
    final updateResult = await _patientViewModel.updateProfile(
      currentProfile: profile,
      name: profile.name,
      phone: profile.phone,
      address: address,
      latitude: latitude,
      longitude: longitude,
    );
    if (mounted) {
      Navigator.of(context, rootNavigator: true).pop();
    }
    if (!updateResult.isSuccess) {
      _showLocationError('locationUpdateFailed');
      return false;
    }

    _cachedProfile = updateResult.profile ?? profile;
    await _saveLocation(
      latitude: latitude,
      longitude: longitude,
      address: address,
    );
    return true;
  }

  void _showLocationLoadingDialog() {
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const AlertDialog(
        content: Row(
          children: [
            CircularProgressIndicator(),
            SizedBox(width: 16),
            Expanded(child: AppText(text: 'updatingLocation')),
          ],
        ),
      ),
    );
  }

  void _showLocationError(String key) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: AppText(text: key, color: Colors.white),
      ),
    );
  }

  Future<String> _locationKey(String suffix) async {
    final userId = await _sessionStorage.readUserId();
    return 'patient_location_${userId ?? 'current'}_$suffix';
  }

  Future<_SavedLocation?> _readSavedLocation() async {
    final preferences = await SharedPreferences.getInstance();
    final latitude = preferences.getDouble(await _locationKey('latitude'));
    final longitude = preferences.getDouble(await _locationKey('longitude'));
    if (latitude == null || longitude == null) return null;
    return _SavedLocation(
      latitude: latitude,
      longitude: longitude,
      address: preferences.getString(await _locationKey('address')),
    );
  }

  Future<void> _saveLocation({
    required double? latitude,
    required double? longitude,
    required String? address,
  }) async {
    final preferences = await SharedPreferences.getInstance();
    final latitudeKey = await _locationKey('latitude');
    final longitudeKey = await _locationKey('longitude');
    final addressKey = await _locationKey('address');
    if (latitude == null || longitude == null) {
      await preferences.remove(latitudeKey);
      await preferences.remove(longitudeKey);
      await preferences.remove(addressKey);
      return;
    }
    await preferences.setDouble(latitudeKey, latitude);
    await preferences.setDouble(longitudeKey, longitude);
    if (address?.trim().isNotEmpty == true) {
      await preferences.setString(addressKey, address!.trim());
    } else {
      await preferences.remove(addressKey);
    }
  }

  void _showImageSelectionError() {
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(context.tr('profileImagePickFailed'))),
    );
  }

  Future<void> _showCreateRequestSheet({
    Uint8List? imageBytes,
    String? imageContentType,
    Map<String, dynamic>? initialRequest,
  }) async {
    final result = await showModalBottomSheet<PatientRequestResult>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _CreateRequestDialog(
        initialImageBytes: imageBytes,
        initialImageContentType: imageContentType,
        initialName: initialRequest?['name']?.toString(),
        initialImageUrl:
            (initialRequest?['image'] ?? initialRequest?['image_url'])
                ?.toString(),
        medicineDatabaseViewModel: _medicineDatabaseViewModel,
        onCreateRequest:
            (name, {imageBytes, imageContentType, imageUrl}) async {
              final result = await _patientViewModel.createRequest(
                name: name,
                imageBytes: imageBytes,
                imageContentType: imageContentType,
                imageUrl: imageUrl,
              );
              if (result.failure == PatientProfileFailure.unauthorized ||
                  result.failure == PatientProfileFailure.missingSession) {
                unawaited(OneSignalService.logout());
              }
              return result;
            },
      ),
    );
    if (!mounted || result == null) {
      return;
    }

    if (result.isSuccess && result.request != null) {
      final request = Map<String, dynamic>.from(result.request!);
      request.putIfAbsent('responses', () => <Map<String, dynamic>>[]);
      setState(() {
        _requests.removeWhere(
          (existing) => existing['id']?.toString() == request['id']?.toString(),
        );
        _requests.insert(0, request);
      });
    }

    final message = result.message?.trim();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          message?.isNotEmpty == true ? message! : context.tr('requestCreated'),
        ),
      ),
    );
  }

  void _updateConnectedDotAnimation() {
    if (_realtimeConnectionStatus.value) {
      if (!_connectedDotController.isAnimating) {
        _connectedDotController.repeat(reverse: true);
      }
    } else {
      _connectedDotController
        ..stop()
        ..value = 1;
    }
  }

  void _openRequestsHistory() {
    final onOpenRequestsHistory = widget.onOpenRequestsHistory;
    if (onOpenRequestsHistory != null) {
      onOpenRequestsHistory();
      return;
    }
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) =>
            PatientRequestsHistoryPage(sessionStorage: _sessionStorage),
      ),
    );
  }

  void _openPharmacies() {
    final onOpenPharmacies = widget.onOpenPharmacies;
    if (onOpenPharmacies != null) {
      onOpenPharmacies();
      return;
    }
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (context) => PatientPharmaciesPage(
          onBack: () => Navigator.of(context).pop(),
          sessionStorage: _sessionStorage,
        ),
      ),
    );
  }

  String _formatRequestDate(BuildContext context, Object? createdAt) {
    final date = DateTime.tryParse(createdAt?.toString() ?? '')?.toLocal();
    if (date == null) {
      return context.tr('todayOrderDate');
    }

    final localizations = MaterialLocalizations.of(context);
    final formattedTime = localizations.formatTimeOfDay(
      TimeOfDay.fromDateTime(date),
    );
    return '${localizations.formatMediumDate(date)} · $formattedTime';
  }

  void _handleNewResponse(Map<String, dynamic> response) {
    _handleResponseEvent(response, replaceExisting: false);
  }

  void _handleResponseUpdated(Map<String, dynamic> response) {
    _handleResponseEvent(response, replaceExisting: true);
  }

  void _handleResponseEvent(
    Map<String, dynamic> response, {
    required bool replaceExisting,
  }) {
    debugPrint("new response added: ${response.toString()}");

    if (!mounted) {
      return;
    }

    final responseData = response['response'] is Map
        ? Map<String, dynamic>.from(response['response'] as Map)
        : response;
    if (responseData['status'] is! bool) {
      debugPrint('Received a pharmacy response without a valid status.');
      return;
    }

    final requestId = responseData['request_id'] ?? response['request_id'];
    if (requestId == null) {
      debugPrint('Received a pharmacy response without a request ID.');
      return;
    }

    final normalizedResponse = <String, dynamic>{
      ...responseData,
      'request_id': requestId,
    };
    final requestIndex = _requests.indexWhere(
      (request) => request['id']?.toString() == requestId.toString(),
    );
    if (requestIndex >= 0) {
      final request = _requests[requestIndex];
      final responses = _responsesForRequest(request);
      final responseId = normalizedResponse['id']?.toString().trim();
      final existingIndex = responseId?.isNotEmpty == true
          ? responses.indexWhere((item) => item['id']?.toString() == responseId)
          : -1;
      if (existingIndex >= 0 && !replaceExisting) {
        return;
      }

      setState(() {
        if (existingIndex >= 0) {
          responses[existingIndex] = normalizedResponse;
        } else {
          responses.insert(0, normalizedResponse);
        }
        _requests[requestIndex] = <String, dynamic>{
          ...request,
          'responses': responses,
        };
      });
    } else {
      unawaited(_loadTodayRequests());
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

  String _requestErrorMessage(BuildContext context) {
    return switch (_requestLoadFailure) {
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

  Future<void> _openRequestDetails(Map<String, dynamic> request) async {
    if (widget.responseStream == null) {
      await _realtimeService?.stopListening();
    }
    if (!mounted) {
      return;
    }

    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => PatientRequestDetailsPage(
          request: Map<String, dynamic>.from(request),
          responses: _responsesForRequest(request),
          responseStream: widget.responseStream,
        ),
      ),
    );

    if (widget.responseStream == null && mounted) {
      Future.delayed(Duration(milliseconds: 600), () async {
        await _initializeRealtime();
        await _loadTodayRequests();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: _loadTodayRequests,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FutureBuilder<PatientProfileResult>(
                    future: _profileFuture,
                    builder: (context, snapshot) {
                      final result = snapshot.data;
                      final firstName = result?.profile?.name.trim();
                      final greeting =
                          snapshot.hasError ||
                              (result != null && !result.isSuccess)
                          ? context.tr('patientGreetingLoadError')
                          : firstName?.isNotEmpty == true
                          ? context.tr(
                              'patientGreetingWithName',
                              namedArgs: {'name': firstName!},
                            )
                          : context.tr('patientGreeting');

                      return Text(
                        greeting,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.start,
                        style: AppTextConstants.headingStyle(
                          context,
                        ).copyWith(color: AppColors.primary, fontSize: 28),
                      );
                    },
                  ),
                  const SizedBox(height: 6),
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: ValueListenableBuilder<bool>(
                      valueListenable: _realtimeConnectionStatus,
                      builder: (context, isConnected, _) => Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        alignment: WrapAlignment.end,
                        children: [
                          FadeTransition(
                            opacity: _connectedDotOpacity,
                            child: Icon(
                              Icons.circle,
                              size: 12,
                              color: isConnected ? Colors.green : Colors.red,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            context.tr(
                              isConnected
                                  ? 'realtimeConnected'
                                  : 'realtimeDisconnected',
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextConstants.bodyStyle(
                              context,
                            ).copyWith(fontSize: 12),
                          ),
                          if (!isConnected)
                            TextButton.icon(
                              onPressed: _isRetryingRealtime
                                  ? null
                                  : _initializeRealtime,
                              icon: _isRetryingRealtime
                                  ? const SizedBox(
                                      width: 14,
                                      height: 14,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Icon(Icons.refresh, size: 18),
                              label: Text(context.tr('retry')),
                              style: TextButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            _OrderMedicineBanner(onOrderNow: _openCreateRequestDialog),
            const SizedBox(height: 32),
            Directionality(
              textDirection: .ltr,
              child: Row(
                children: [
                  Expanded(
                    child: _ShortcutCard(
                      icon: Icons.near_me_outlined,
                      title: 'nearestPharmacy',
                      subtitle: 'browseMap',
                      onTap: _openPharmacies,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _ShortcutCard(
                      icon: Icons.cached,
                      title: 'reorder',
                      subtitle: 'previousOrders',
                      //onTap: _openReorder,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _ShortcutCard(
                      icon: Icons.document_scanner_outlined,
                      title: 'newPrescription',
                      subtitle: 'uploadPrescription',
                      highlighted: true,
                      onTap: _openPrescriptionRequest,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 36),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  context.tr('recentOrders'),
                  style: AppTextConstants.headingStyle(
                    context,
                  ).copyWith(fontSize: 25, color: AppColors.primary),
                ),
                TextButton.icon(
                  onPressed: _openRequestsHistory,
                  icon: const Icon(Icons.arrow_forward_ios_outlined),
                  label: Text(context.tr('viewAllOrders')),
                  iconAlignment: IconAlignment.end,
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.primary,
                    textStyle: AppTextConstants.bodyStyle(context),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (_isLoadingRequests && _requests.isEmpty)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_requestLoadFailure != null && _requests.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Column(
                  children: [
                    Text(
                      _requestErrorMessage(context),
                      textAlign: TextAlign.center,
                      style: AppTextConstants.bodyStyle(
                        context,
                      ).copyWith(color: AppColors.grey),
                    ),
                    TextButton.icon(
                      onPressed: _loadTodayRequests,
                      icon: const Icon(Icons.refresh),
                      label: Text(context.tr('retry')),
                    ),
                  ],
                ),
              )
            else if (_requests.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Text(
                  context.tr('noRecentOrders'),
                  textAlign: TextAlign.center,
                  style: AppTextConstants.bodyStyle(
                    context,
                  ).copyWith(color: AppColors.grey),
                ),
              )
            else
              for (final request in _requests)
                PatientRequestWidget(
                  key: ValueKey('request-card-${request['id']}'),
                  name: request['name']?.toString() ?? '',
                  date: _formatRequestDate(context, request['created_at']),
                  acceptedCount: _responseCount(request, available: true),
                  rejectedCount: _responseCount(request, available: false),
                  isActive:
                      request['status'] == 'pending' ||
                      request['status'] == 'active',
                  status: request['status']?.toString(),
                  translateName: false,
                  translateDate: false,
                  onTap: () => _openRequestDetails(request),
                ),
          ],
        ),
      ),
    );
  }
}

enum _LocationChoice { grant, saved, cancel }

class _SavedLocation {
  const _SavedLocation({
    required this.latitude,
    required this.longitude,
    this.address,
  });

  final double latitude;
  final double longitude;
  final String? address;
}

class _CreateRequestDialog extends StatefulWidget {
  const _CreateRequestDialog({
    required this.onCreateRequest,
    required this.medicineDatabaseViewModel,
    this.initialName,
    this.initialImageUrl,
    this.initialImageBytes,
    this.initialImageContentType,
  });

  final Uint8List? initialImageBytes;
  final String? initialImageContentType;
  final String? initialName;
  final String? initialImageUrl;
  final Future<PatientRequestResult> Function(
    String name, {
    Uint8List? imageBytes,
    String? imageContentType,
    String? imageUrl,
  })
  onCreateRequest;
  final MedicineDatabaseViewModel medicineDatabaseViewModel;

  @override
  State<_CreateRequestDialog> createState() => _CreateRequestDialogState();
}

class _CreateRequestDialogState extends State<_CreateRequestDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _imagePicker = ImagePicker();
  Timer? _medicineSearchDebounce;
  int _medicineSearchGeneration = 0;
  List<MedicineSuggestion> _medicineSuggestions = const [];
  bool _isLoadingMedicineSuggestions = false;
  Uint8List? _imageBytes;
  String? _imageContentType;
  String? _existingImageUrl;
  bool _isSubmitting = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _imageBytes = widget.initialImageBytes;
    _imageContentType = widget.initialImageContentType;
    _existingImageUrl = widget.initialImageUrl?.trim();
    _nameController.text = widget.initialName?.trim() ?? '';
  }

  @override
  void dispose() {
    _medicineSearchDebounce?.cancel();
    _nameController.dispose();
    super.dispose();
  }

  void _onMedicineNameChanged(String value) {
    _medicineSearchDebounce?.cancel();
    final query = value.trim();
    final generation = ++_medicineSearchGeneration;
    if (query.isEmpty) {
      if (mounted) {
        setState(() {
          _isLoadingMedicineSuggestions = false;
          _medicineSuggestions = const [];
        });
      }
      return;
    }

    setState(() => _isLoadingMedicineSuggestions = true);
    _medicineSearchDebounce = Timer(
      const Duration(milliseconds: 180),
      () async {
        List<MedicineSuggestion> suggestions = const [];
        try {
          suggestions = await widget.medicineDatabaseViewModel.search(
            query,
            limit: 7,
          );
        } catch (error) {
          debugPrint('Could not search local medicines database: $error');
        }
        if (!mounted || generation != _medicineSearchGeneration) {
          return;
        }
        setState(() {
          _isLoadingMedicineSuggestions = false;
          _medicineSuggestions = suggestions;
        });
      },
    );
  }

  void _selectMedicine(MedicineSuggestion suggestion) {
    final languageCode = Localizations.localeOf(context).languageCode;
    final name = suggestion.getDisplayName(languageCode);
    _nameController
      ..value = TextEditingValue(
        text: name,
        selection: TextSelection.collapsed(offset: name.length),
      );
    setState(() => _medicineSuggestions = const []);
  }

  Future<void> _selectImage(ImageSource source) async {
    try {
      final image = await _imagePicker.pickImage(
        source: source,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
        requestFullMetadata: false,
      );
      if (image == null) {
        return;
      }

      final bytes = await image.readAsBytes();
      if (!mounted) {
        return;
      }
      setState(() {
        _imageBytes = bytes;
        _imageContentType = image.mimeType;
        _existingImageUrl = null;
        _errorMessage = null;
      });
    } on PlatformException {
      _showImageSelectionError();
    } on FileSystemException {
      _showImageSelectionError();
    }
  }

  void _showImageSelectionError() {
    if (!mounted) {
      return;
    }
    setState(() => _errorMessage = context.tr('profileImagePickFailed'));
  }

  Future<void> _createRequest() async {
    if (_isSubmitting || !(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    final result = await widget.onCreateRequest(
      _nameController.text.trim(),
      imageBytes: _imageBytes,
      imageContentType: _imageContentType,
      imageUrl: _existingImageUrl,
    );
    if (!mounted) {
      return;
    }
    if (result.isSuccess) {
      final request = Map<String, dynamic>.from(result.request!);
      request['name'] = _nameController.text.trim();
      request.putIfAbsent('created_at', () => DateTime.now().toIso8601String());
      Navigator.of(
        context,
      ).pop(PatientRequestResult.success(request, message: result.message));
      return;
    }

    setState(() {
      _isSubmitting = false;
      final message = result.message?.trim();
      _errorMessage = message?.isNotEmpty == true
          ? message
          : switch (result.failure) {
              PatientProfileFailure.connection => context.tr(
                'profileConnectionError',
              ),
              PatientProfileFailure.unauthorized => context.tr(
                'profileUnauthorizedError',
              ),
              PatientProfileFailure.forbidden => context.tr(
                'profileForbiddenError',
              ),
              PatientProfileFailure.missingSession ||
              PatientProfileFailure.storage => context.tr(
                'profileSessionError',
              ),
              _ => context.tr('requestCreateFailed'),
            };
    });
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOut,
      margin: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      width: double.infinity,
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.9,
      ),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(Icons.medication_outlined, color: AppColors.primary),
                    const SizedBox(width: 10),
                    Expanded(child: Text(context.tr('createMedicineRequest'))),
                  ],
                ),
                const SizedBox(height: 20),
                TextFormField(
                  controller: _nameController,
                  autofocus: true,
                  textInputAction: TextInputAction.done,
                  decoration: InputDecoration(
                    labelText: context.tr(
                      _imageBytes == null &&
                              _existingImageUrl?.isNotEmpty != true
                          ? 'medicineName'
                          : 'medicineNameOptional',
                    ),
                    prefixIcon: const Icon(Icons.medication_outlined),
                    filled: true,
                    fillColor: AppColors.background,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onChanged: _onMedicineNameChanged,
                  validator: (value) =>
                      value?.trim().isEmpty != false &&
                          _imageBytes == null &&
                          _existingImageUrl?.isNotEmpty != true
                      ? context.tr('medicineNameOrImageRequired')
                      : null,
                ),
                // if (_isLoadingMedicineSuggestions)
                //   const Padding(
                //     padding: EdgeInsets.only(top: 8),
                //     child: Align(
                //       alignment: AlignmentDirectional.centerStart,
                //       child: SizedBox(
                //         width: 18,
                //         height: 18,
                //         child: CircularProgressIndicator(strokeWidth: 2),
                //       ),
                //     ),
                //   ),
                // if (_medicineSuggestions.isNotEmpty)
                //   Container(
                //     margin: const EdgeInsets.only(top: 8),
                //     decoration: BoxDecoration(
                //       color: Colors.white,
                //       border: Border.all(color: AppColors.stroke),
                //       borderRadius: BorderRadius.circular(12),
                //     ),
                //     clipBehavior: Clip.antiAlias,
                //     child: Column(
                //       mainAxisSize: MainAxisSize.min,
                //       children: [
                //         for (final suggestion in _medicineSuggestions)
                //           InkWell(
                //             onTap: _isSubmitting
                //                 ? null
                //                 : () => _selectMedicine(suggestion),
                //             child: Padding(
                //               padding: const EdgeInsets.symmetric(
                //                 horizontal: 14,
                //                 vertical: 10,
                //               ),
                //               child: Align(
                //                 alignment: AlignmentDirectional.centerStart,
                //                 child: AppText(
                //                   text: suggestion.getDisplayName(
                //                     Localizations.localeOf(
                //                       context,
                //                     ).languageCode,
                //                   ),
                //                   translate: false,
                //                 ),
                //               ),
                //             ),
                //           ),
                //       ],
                //     ),
                //   ),
                const SizedBox(height: 16),
                Container(
                  height: 150,
                  decoration: BoxDecoration(
                    color: AppColors.background,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.stroke),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child:
                      _imageBytes == null &&
                          _existingImageUrl?.isNotEmpty != true
                      ? Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.add_a_photo_outlined,
                              color: AppColors.grey,
                              size: 32,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              context.tr('prescriptionImageOptional'),
                              style: AppTextConstants.bodyStyle(
                                context,
                              ).copyWith(color: AppColors.grey, fontSize: 13),
                            ),
                          ],
                        )
                      : Stack(
                          fit: StackFit.expand,
                          children: [
                            _imageBytes != null
                                ? Image.memory(
                                    _imageBytes!,
                                    key: const ValueKey(
                                      'selected-prescription-image',
                                    ),
                                    fit: BoxFit.cover,
                                  )
                                : Image.network(
                                    _existingImageUrl!,
                                    key: const ValueKey(
                                      'existing-request-image',
                                    ),
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, _, _) => const Center(
                                      child: Icon(Icons.broken_image_outlined),
                                    ),
                                  ),
                            Positioned(
                              top: 6,
                              right: 6,
                              child: IconButton.filled(
                                onPressed: _isSubmitting
                                    ? null
                                    : () => setState(() {
                                        _imageBytes = null;
                                        _imageContentType = null;
                                        _existingImageUrl = null;
                                      }),
                                icon: const Icon(Icons.close),
                                tooltip: context.tr('removeSelectedImage'),
                                style: IconButton.styleFrom(
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                ),
                const SizedBox(height: 12),
                Row(
                  key: const ValueKey('image-picker-actions'),
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _isSubmitting
                            ? null
                            : () => _selectImage(ImageSource.camera),
                        icon: const Icon(Icons.photo_camera_outlined),
                        label: Text(
                          context.tr('takePhoto'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        style: OutlinedButton.styleFrom(
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _isSubmitting
                            ? null
                            : () => _selectImage(ImageSource.gallery),
                        icon: const Icon(Icons.photo_library_outlined),
                        label: Text(
                          context.tr('chooseFromGallery'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        style: OutlinedButton.styleFrom(
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                if (_errorMessage != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    _errorMessage!,
                    style: AppTextConstants.bodyStyle(
                      context,
                    ).copyWith(color: Colors.red.shade700, fontSize: 13),
                  ),
                ],
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: TextButton(
                        onPressed: _isSubmitting
                            ? null
                            : () => Navigator.of(context).pop(),
                        style: TextButton.styleFrom(
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        child: Text(context.tr('cancel')),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: _isSubmitting ? null : _createRequest,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        child: _isSubmitting
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : Text(context.tr('createRequest')),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _OrderMedicineBanner extends StatelessWidget {
  const _OrderMedicineBanner({required this.onOrderNow});

  final VoidCallback onOrderNow;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: Container(
        height: 200,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF00475D), Color(0xFF003B49)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Stack(
          children: [
            Positioned.directional(
              textDirection: context.locale == Locale("ar") ? .rtl : .ltr,
              end: 0,
              start: 0,
              bottom: 0,
              top: 0,
              child: Transform(
                alignment: Alignment.center,
                transform: Matrix4.diagonal3Values(
                  context.locale.languageCode == 'en' ? -1 : 1,
                  1,
                  1,
                ),
                child: Image.asset(
                  'assets/images/patient_home_top.png',
                  fit: BoxFit.fill,
                ),
              ),
            ),
            Positioned.directional(
              textDirection: context.locale == Locale("ar") ? .rtl : .ltr,
              top: 20,
              start: 18,
              bottom: 16,
              child: Align(
                alignment: AlignmentDirectional.topStart,
                child: SizedBox(
                  width: MediaQuery.sizeOf(context).width * 0.7,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.tr('findMedicineTitle'),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.start,
                        style: AppTextConstants.headingStyle(
                          context,
                        ).copyWith(color: Colors.white, fontSize: 23),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        context.tr('findMedicineDescription'),
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextConstants.bodyStyle(
                          context,
                        ).copyWith(color: Colors.white, fontSize: 13),
                      ),
                      const Spacer(),
                      ElevatedButton(
                        onPressed: onOrderNow,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.accent,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 22,
                            vertical: 10,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                          ),
                        ),
                        child: Text(
                          context.tr('orderNow'),
                          style: AppTextConstants.subheadingStyle(
                            context,
                          ).copyWith(color: Colors.white, fontSize: 19),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ShortcutCard extends StatelessWidget {
  const _ShortcutCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.highlighted = false,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool highlighted;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: Container(
          height: 156,
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(22),
            border: highlighted
                ? Border.all(color: AppColors.decoration)
                : null,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 4,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircleAvatar(
                radius: 25,
                backgroundColor: highlighted
                    ? const Color(0xFFBDF5E4)
                    : const Color(0xFFE9EDFF),
                child: Icon(
                  icon,
                  color: highlighted
                      ? const Color(0xFF007A61)
                      : AppColors.primary,
                  size: 28,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                context.tr(title),
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextConstants.subheadingStyle(
                  context,
                ).copyWith(fontSize: 15, color: const Color(0xFF182238)),
              ),
              const SizedBox(height: 4),
              Text(
                context.tr(subtitle),
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextConstants.bodyStyle(
                  context,
                ).copyWith(fontSize: 13, color: Colors.blueGrey),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
