import 'package:dawak/models/pharmacy_page.dart';
import 'package:dawak/network/api_endpoints.dart';
import 'package:dawak/network/base_api.dart';
import 'package:dawak/views/views_constants/app_colors.dart';
import 'package:dawak/views/widgets/app_text.dart';
import 'package:dawak/views/widgets/pharmacy_widget.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

class GuestPharmaciesPage extends StatefulWidget {
  const GuestPharmaciesPage({super.key, this.api});

  final BaseApi? api;

  @override
  State<StatefulWidget> createState() => _GuestPharmaciesPageState();
}

class _GuestPharmaciesPageState extends State<GuestPharmaciesPage> {
  static const _pageSize = 20;

  final _searchController = TextEditingController();
  final _scrollController = ScrollController();
  final List<PharmacyListItem> _pharmacies = [];
  late final BaseApi _api;
  late final bool _ownsApi;
  int _currentPage = 0;
  int _requestGeneration = 0;
  bool _hasNextPage = true;
  bool _isLoadingInitial = true;
  bool _isLoadingMore = false;
  String? _initialError;
  String? _loadMoreError;

  @override
  void initState() {
    super.initState();
    _ownsApi = widget.api == null;
    _api = widget.api ?? BaseApi();
    _scrollController.addListener(_handleScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _loadPage(reset: true);
      }
    });
  }

  @override
  void dispose() {
    _scrollController
      ..removeListener(_handleScroll)
      ..dispose();
    _searchController.dispose();
    if (_ownsApi) {
      _api.close();
    }
    super.dispose();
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
    try {
      final endpoint = Uri(
        path: ApiEndpoints.pharmacies,
        queryParameters: {'page': '$page', 'limit': '$_pageSize'},
      ).toString();
      final response = await _api.get(endpoint);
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
    });
  }

  Widget _errorMessage(String key, VoidCallback onRetry) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppText(text: key, color: AppColors.grey),
          const SizedBox(height: 8),
          TextButton(
            onPressed: onRetry,
            child: AppText(text: 'retry'),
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
    return RefreshIndicator(
      onRefresh: () => _loadPage(reset: true),
      child: ListView.separated(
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
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: .end,
        children: [
          TextField(
            controller: _searchController,
            decoration: InputDecoration(
              label: AppText(text: "searchPlaceholder"),
              filled: true,
              fillColor: Colors.white,
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: AppColors.stroke),
              ),

              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: AppColors.primary),
              ),

              prefixIcon: Icon(Icons.search_outlined, color: AppColors.grey),
            ),

            onTapOutside: (event) => FocusScope.of(context).unfocus(),
          ),
          const SizedBox(height: 8),
          IconButton(onPressed: () {}, icon: Icon(Icons.tune_outlined)),
          const SizedBox(height: 8),
          Expanded(child: _buildPharmacyList()),
        ],
      ),
    );
  }
}
