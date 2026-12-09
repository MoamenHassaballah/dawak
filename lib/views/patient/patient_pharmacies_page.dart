import 'dart:async';
import 'dart:convert';

import 'package:dawak/network/api_endpoints.dart';
import 'package:dawak/network/base_api.dart';
import 'package:dawak/storage/auth_session_storage.dart';
import 'package:dawak/views/views_constants/app_colors.dart';
import 'package:dawak/views/views_constants/app_text_constants.dart';
import 'package:dawak/views/widgets/app_text.dart';
import 'package:dawak/views/widgets/pharmacy_widget.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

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
  final List<_Pharmacy> _pharmacies = [];
  late final BaseApi _api;
  late final bool _ownsApi;
  late final AuthSessionStorage _sessionStorage;
  Timer? _searchDebounce;
  int _currentPage = 0;
  int _requestGeneration = 0;
  bool _hasNextPage = true;
  bool _isLoadingInitial = true;
  bool _isLoadingMore = false;
  String _searchQuery = '';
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
        _loadPage(reset: true);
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

    late _PharmacyPageResponse pageResponse;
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
          pageResponse = _PharmacyPageResponse.fromResponse(response);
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

  Widget _buildPharmacyList() {
    if (_isLoadingInitial && _pharmacies.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_initialError != null && _pharmacies.isEmpty) {
      return _errorMessage(_initialError!, () => _loadPage(reset: true));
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
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      child: Column(
        children: [
          Row(
            children: [
              AppText(
                text: 'pharmacies',
                style: AppTextConstants.headingStyle(
                  context,
                ).copyWith(fontSize: 24),
              ),
              const Spacer(),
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
          Align(
            alignment: Alignment.centerLeft,
            child: Icon(Icons.tune, color: AppColors.primary),
          ),
          const SizedBox(height: 4),
          Expanded(child: _buildPharmacyList()),
        ],
      ),
    );
  }
}

class _Pharmacy {
  const _Pharmacy({required this.id, this.name, this.address, this.phone});

  factory _Pharmacy.fromJson(Object? json) {
    if (json is! Map<String, dynamic>) {
      throw const FormatException('Pharmacy entry is invalid.');
    }

    final id = json['id'];
    if (id is! String || id.trim().isEmpty) {
      throw const FormatException('Pharmacy ID is invalid.');
    }

    return _Pharmacy(
      id: id,
      name: _optionalString(json, 'name'),
      address: _optionalString(json, 'address'),
      phone: _optionalString(json, 'phone'),
    );
  }

  final String id;
  final String? name;
  final String? address;
  final String? phone;
}

class _PharmacyPageResponse {
  const _PharmacyPageResponse({
    required this.pharmacies,
    required this.page,
    required this.hasNextPage,
  });

  factory _PharmacyPageResponse.fromResponse(http.Response response) {
    final decoded = jsonDecode(response.body);
    if (decoded is! Map<String, dynamic> || decoded['success'] != true) {
      throw const FormatException('Pharmacy list response is invalid.');
    }

    final rawPharmacies = decoded['pharmacies'];
    final pagination = decoded['pagination'];
    if (rawPharmacies is! List ||
        pagination is! Map<String, dynamic> ||
        pagination['page'] is! num ||
        pagination['hasNextPage'] is! bool) {
      throw const FormatException('Pharmacy list pagination is invalid.');
    }

    return _PharmacyPageResponse(
      pharmacies: rawPharmacies.map(_Pharmacy.fromJson).toList(),
      page: (pagination['page'] as num).toInt(),
      hasNextPage: pagination['hasNextPage'] as bool,
    );
  }

  final List<_Pharmacy> pharmacies;
  final int page;
  final bool hasNextPage;
}

String? _optionalString(Map<String, dynamic> data, String key) {
  final value = data[key];
  if (value == null) {
    return null;
  }
  if (value is! String) {
    throw FormatException('Pharmacy $key is invalid.');
  }
  return value;
}
