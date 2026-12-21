import 'dart:async';
import 'dart:ui' as ui;

import 'package:dawak/network/api_endpoints.dart';
import 'package:dawak/network/base_api.dart';
import 'package:dawak/models/pharmacy_page.dart';
import 'package:dawak/storage/auth_session_storage.dart';
import 'package:dawak/views/views_constants/app_colors.dart';
import 'package:dawak/views/views_constants/app_text_constants.dart';
import 'package:dawak/views/widgets/app_text.dart';
import 'package:dawak/views/widgets/pharmacy_widget.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';

class PatientPharmaciesPage extends StatefulWidget {
  const PatientPharmaciesPage({
    super.key,
    required this.onBack,
    this.api,
    this.sessionStorage,
  });

  final VoidCallback onBack;
  final BaseApi? api;
  final AuthSessionStorage? sessionStorage;

  @override
  State<PatientPharmaciesPage> createState() => _PatientPharmaciesPageState();
}

class _PatientPharmaciesPageState extends State<PatientPharmaciesPage> {
  static const _pageSize = 20;

  final _searchController = TextEditingController();
  final _scrollController = ScrollController();
  final List<PharmacyListItem> _pharmacies = [];
  late final BaseApi _api;
  late final bool _ownsApi;
  late final AuthSessionStorage _sessionStorage;
  Timer? _searchDebounce;
  int _currentPage = 0;
  int _requestGeneration = 0;
  bool _hasNextPage = true;
  bool _isLoadingInitial = true;
  bool _isLoadingMore = false;
  bool _isResolvingLocation = false;
  String _searchQuery = '';
  String? _sort = 'nearest';
  Position? _userPosition;
  String? _initialError;
  String? _loadMoreError;

  @override
  void initState() {
    super.initState();
    _ownsApi = widget.api == null;
    _api = widget.api ?? BaseApi();
    _sessionStorage = widget.sessionStorage ?? SecureAuthSessionStorage();
    _scrollController.addListener(_handleScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _initializePage();
      }
    });
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _scrollController
      ..removeListener(_handleScroll)
      ..dispose();
    _searchController.dispose();
    if (_ownsApi) {
      _api.close();
    }
    super.dispose();
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 350), () {
      if (!mounted) {
        return;
      }
      _searchQuery = value.trim();
      _loadPage(reset: true);
    });
  }

  void _submitSearch(String value) {
    _searchDebounce?.cancel();
    _searchQuery = value.trim();
    _loadPage(reset: true);
  }

  void _handleScroll() {
    if (!_scrollController.hasClients) {
      return;
    }
    if (_scrollController.position.extentAfter < 240) {
      _loadPage(reset: false);
    }
  }

  Future<void> _initializePage() async {
    if (!mounted) {
      return;
    }

    setState(() => _isResolvingLocation = true);
    Position? position;
    try {
      position = await _getUserPosition().timeout(
        const Duration(seconds: 5),
        onTimeout: () {
          _showLocationError('locationTimeout');
          return null;
        },
      );
    } finally {
      if (mounted) {
        setState(() => _isResolvingLocation = false);
      }
    }

    if (!mounted || position == null) {
      if (mounted) {
        setState(() {
          _isLoadingInitial = false;
          _initialError = null;
        });
        await _loadPage(reset: true);
      }
      return;
    }

    _userPosition = position;
    await _loadPage(reset: true);
  }

  Future<void> _openFilter() async {
    final selectedSort = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.stroke,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              const SizedBox(height: 20),
              AppText(
                text: 'filterPharmacies',
                style: AppTextConstants.subheadingStyle(sheetContext),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              ...['latest', 'oldest', 'nearest', 'farthest'].map(
                (sort) => RadioListTile<String>(
                  value: sort,
                  groupValue: _sort ?? 'latest',
                  activeColor: AppColors.primary,
                  contentPadding: EdgeInsets.zero,
                  title: AppText(text: sort),
                  onChanged: (value) => Navigator.of(sheetContext).pop(value),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    final requiresLocation =
        selectedSort == 'nearest' || selectedSort == 'farthest';
    if (!mounted ||
        selectedSort == null ||
        (selectedSort == _sort && !requiresLocation)) {
      return;
    }

    if (requiresLocation) {
      setState(() => _isResolvingLocation = true);
      Position? position;
      try {
        position = await _getUserPosition().timeout(
          const Duration(seconds: 5),
          onTimeout: () {
            _showLocationError('locationTimeout');
            return null;
          },
        );
      } finally {
        if (mounted) {
          setState(() => _isResolvingLocation = false);
        }
      }
      if (!mounted || position == null) {
        return;
      }
      _userPosition = position;
    }

    setState(() => _sort = selectedSort);
    _loadPage(reset: true);
  }

  Future<Position?> _getUserPosition() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        _showLocationError('locationServiceDisabled');
        return null;
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.unableToDetermine) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied) {
        _showLocationError('locationPermissionDenied');
        return null;
      }
      if (permission == LocationPermission.deniedForever) {
        _showLocationError('locationPermissionPermanentlyDenied');
        return null;
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 5),
        ),
      );
      if (!position.latitude.isFinite || !position.longitude.isFinite) {
        _showLocationError('locationUnavailable');
        return null;
      }
      return position;
    } on TimeoutException {
      _showLocationError('locationTimeout');
    } on LocationServiceDisabledException {
      _showLocationError('locationServiceDisabled');
    } on PermissionDeniedException {
      _showLocationError('locationPermissionDenied');
    } on PlatformException {
      _showLocationError('locationUnavailable');
    } catch (error) {
      debugPrint('Could not get user location for pharmacy sorting: $error');
      _showLocationError('locationUnavailable');
    }
    return null;
  }

  void _showLocationError(String key) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: AppText(text: key)));
  }

  Future<void> _loadPage({required bool reset}) async {
    if (!reset && (_isLoadingInitial || _isLoadingMore || !_hasNextPage)) {
      return;
    }

    final generation = reset ? ++_requestGeneration : _requestGeneration;
    final page = reset ? 1 : _currentPage + 1;
    setState(() {
      if (reset) {
        _pharmacies.clear();
        _currentPage = 0;
        _hasNextPage = true;
        _initialError = null;
        _loadMoreError = null;
        _isLoadingInitial = true;
        _isLoadingMore = false;
      } else {
        _loadMoreError = null;
        _isLoadingMore = true;
      }
    });

    late PharmacyPageResponse pageResponse;
    String? errorKey;
    String? accessToken;
    try {
      accessToken = await _sessionStorage.readAccessToken();
    } on PlatformException catch (error) {
      debugPrint('Could not read session for pharmacy list: $error');
      errorKey = 'profileSessionError';
    } on FormatException catch (error) {
      debugPrint('Stored session for pharmacy list is invalid: $error');
      errorKey = 'profileSessionError';
    }

    if (errorKey == null && accessToken?.trim().isEmpty != false) {
      debugPrint('No access token found for pharmacy list.');
      errorKey = 'profileSessionError';
    }

    if (errorKey == null) {
      try {
        final queryParameters = <String, String>{
          'page': '$page',
          'limit': '$_pageSize',
          if (_searchQuery.isNotEmpty) 'search': _searchQuery,
          if (_sort != null &&
              !((_sort == 'nearest' || _sort == 'farthest') &&
                  _userPosition == null))
            'sort': _sort!,
          if ((_sort == 'nearest' || _sort == 'farthest') &&
              _userPosition != null) ...{
            'latitude': '${_userPosition!.latitude}',
            'longitude': '${_userPosition!.longitude}',
          },
        };
        final endpoint = Uri(
          path: ApiEndpoints.pharmacies,
          queryParameters: queryParameters,
        ).toString();
        final response = await _api.get(
          endpoint,
          headers: {'Authorization': 'Bearer ${accessToken!.trim()}'},
        );
        if (response.statusCode < 200 || response.statusCode >= 300) {
          debugPrint('Could not load pharmacies: HTTP ${response.statusCode}.');
          errorKey = 'pharmaciesLoadFailed';
        } else {
          pageResponse = PharmacyPageResponse.fromResponse(response);
          if (pageResponse.page != page) {
            throw const FormatException(
              'Pharmacy pagination returned an unexpected page.',
            );
          }
        }
      } on http.ClientException catch (error) {
        debugPrint('Could not connect to load pharmacies: $error');
        errorKey = 'pharmaciesConnectionError';
      } on FormatException catch (error) {
        debugPrint('Pharmacy list response is invalid: $error');
        errorKey = 'pharmaciesLoadFailed';
      }
    }

    if (!mounted || generation != _requestGeneration) {
      return;
    }
    setState(() {
      _isLoadingInitial = false;
      _isLoadingMore = false;
      if (errorKey != null) {
        if (page == 1) {
          _initialError = errorKey;
        } else {
          _loadMoreError = errorKey;
        }
        return;
      }

      final knownIds = _pharmacies.map((pharmacy) => pharmacy.id).toSet();
      for (final pharmacy in pageResponse.pharmacies) {
        if (knownIds.add(pharmacy.id)) {
          _pharmacies.add(pharmacy);
        }
      }
      _currentPage = pageResponse.page;
      _hasNextPage = pageResponse.hasNextPage;
      _initialError = null;
      _loadMoreError = null;
    });
  }

  Widget _errorMessage(String key, VoidCallback onRetry) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppText(text: key, color: AppColors.grey),
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh),
            label: Text(context.tr('retry')),
          ),
        ],
      ),
    );
  }

  Future<bool> _confirmExternalAction({
    required String title,
    required String message,
    required String confirmLabel,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: AppText(
          text: title,
          style: AppTextConstants.headingStyle(context),
        ),
        content: AppText(text: message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: AppText(text: 'cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: AppText(text: confirmLabel),
          ),
        ],
      ),
    );
    return confirmed == true;
  }

  Future<void> _openPharmacyLocation(PharmacyListItem pharmacy) async {
    final latitude = pharmacy.latitude;
    final longitude = pharmacy.longitude;
    if (latitude == null || longitude == null) {
      return;
    }

    final confirmed = await _confirmExternalAction(
      title: 'confirmOpenMapsTitle',
      message: 'confirmOpenMapsMessage',
      confirmLabel: 'openMaps',
    );
    if (!confirmed || !mounted) {
      return;
    }

    final uri = Uri.https('www.google.com', '/maps/search/', {
      'api': '1',
      'query': '$latitude,$longitude',
    });
    await _launchExternalAction(uri);
  }

  Future<void> _callPharmacy(PharmacyListItem pharmacy) async {
    final phone = pharmacy.phone?.trim();
    if (phone == null || phone.isEmpty) {
      return;
    }

    final confirmed = await _confirmExternalAction(
      title: 'confirmCallPharmacyTitle',
      message: 'confirmCallPharmacyMessage',
      confirmLabel: 'callPharmacy',
    );
    if (!confirmed || !mounted) {
      return;
    }

    await _launchExternalAction(Uri(scheme: 'tel', path: phone));
  }

  Future<void> _launchExternalAction(Uri uri) async {
    try {
      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (!launched && mounted) {
        _showExternalActionError();
      }
    } on PlatformException catch (error) {
      debugPrint('Could not launch pharmacy contact action: $error');
      if (mounted) {
        _showExternalActionError();
      }
    }
  }

  void _showExternalActionError() {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(context.tr('externalActionFailed'))));
  }

  Widget _buildPharmacyList() {
    if (_isLoadingInitial && _pharmacies.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_initialError != null && _pharmacies.isEmpty) {
      return _errorMessage(_initialError!, _initializePage);
    }
    if (_pharmacies.isEmpty) {
      return Center(
        child: AppText(text: 'noPharmaciesFound', color: AppColors.grey),
      );
    }

    final hasFooter = _isLoadingMore || _loadMoreError != null;
    return ListView.separated(
      controller: _scrollController,
      itemCount: _pharmacies.length + (hasFooter ? 1 : 0),
      padding: const EdgeInsets.symmetric(horizontal: 2),
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        if (index >= _pharmacies.length) {
          if (_loadMoreError != null) {
            return _errorMessage(
              _loadMoreError!,
              () => _loadPage(reset: false),
            );
          }
          return const Padding(
            padding: EdgeInsets.all(16),
            child: Center(child: CircularProgressIndicator()),
          );
        }

        final pharmacy = _pharmacies[index];
        return PharmacyWidget(
          key: ValueKey(pharmacy.id),
          name: pharmacy.name,
          address: pharmacy.address,
          phone: pharmacy.phone,
          imageUrl: pharmacy.imageUrl,
          onAddressTap: pharmacy.latitude != null && pharmacy.longitude != null
              ? () => unawaited(_openPharmacyLocation(pharmacy))
              : null,
          onPhoneTap: pharmacy.phone?.trim().isNotEmpty == true
              ? () => unawaited(_callPharmacy(pharmacy))
              : null,
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Column(
            children: [
              Row(
                textDirection: ui.TextDirection.ltr,
                children: [
                  IconButton(
                    onPressed: _openFilter,
                    tooltip: context.tr('filterPharmacies'),
                    icon: Icon(Icons.tune, color: AppColors.primary),
                  ),
                  const Spacer(),
                  AppText(
                    text: 'pharmacies',
                    style: AppTextConstants.headingStyle(
                      context,
                    ).copyWith(fontSize: 24),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _searchController,
                textAlign: TextAlign.start,
                decoration: InputDecoration(
                  hintText: context.tr('searchPlaceholder'),
                  hintStyle: AppTextConstants.bodyStyle(
                    context,
                  ).copyWith(color: AppColors.grey),
                  filled: true,
                  fillColor: Colors.white,
                  suffixIcon: Icon(Icons.search, color: AppColors.primary),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: AppColors.stroke),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: AppColors.primary),
                  ),
                ),
                onChanged: _onSearchChanged,
                onSubmitted: _submitSearch,
                onTapOutside: (_) => FocusScope.of(context).unfocus(),
              ),
              const SizedBox(height: 4),
              Expanded(child: _buildPharmacyList()),
            ],
          ),
        ),
        if (_isResolvingLocation)
          const Positioned.fill(
            child: ColoredBox(
              color: Color(0x66000000),
              child: Center(child: CircularProgressIndicator()),
            ),
          ),
      ],
    );
  }
}
