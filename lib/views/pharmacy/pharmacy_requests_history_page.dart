import 'dart:async';

import 'package:dawak/network/one_signal_service.dart';
import 'package:dawak/storage/auth_session_storage.dart';
import 'package:dawak/viewmodels/pharmacy_viewmodel.dart';
import 'package:dawak/views/pharmacy/pharmacy_requests_widget.dart';
import 'package:dawak/views/views_constants/app_colors.dart';
import 'package:dawak/views/views_constants/app_text_constants.dart';
import 'package:dawak/views/widgets/app_text.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

class PharmacyRequestsHistoryPage extends StatefulWidget {
  const PharmacyRequestsHistoryPage({
    super.key,
    this.viewModel,
    this.sessionStorage,
  });

  final PharmacyViewModel? viewModel;
  final AuthSessionStorage? sessionStorage;

  @override
  State<PharmacyRequestsHistoryPage> createState() =>
      _PharmacyRequestsHistoryPageState();
}

class _PharmacyRequestsHistoryPageState
    extends State<PharmacyRequestsHistoryPage> {
  final List<PharmacyRequest> _requests = [];
  final ScrollController _scrollController = ScrollController();
  late final PharmacyViewModel _viewModel;
  late final bool _ownsViewModel;

  int _currentPage = 0;
  int _requestGeneration = 0;
  bool _hasNextPage = true;
  bool _isLoadingInitial = true;
  bool _isLoadingMore = false;
  PharmacyProfileFailure? _initialFailure;
  PharmacyProfileFailure? _loadMoreFailure;
  String _sort = 'latest';
  String _responseStatus = 'all';

  @override
  void initState() {
    super.initState();
    _ownsViewModel = widget.viewModel == null;
    _viewModel =
        widget.viewModel ??
        PharmacyViewModel(
          sessionStorage: widget.sessionStorage ?? SecureAuthSessionStorage(),
        );
    _scrollController.addListener(_handleScroll);
    _loadPage(reset: true);
  }

  @override
  void dispose() {
    _scrollController
      ..removeListener(_handleScroll)
      ..dispose();
    if (_ownsViewModel) {
      _viewModel.dispose();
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

    final result = await _viewModel.getRequests(
      page: page,
      limit: 10,
      sort: _sort,
      responseStatus: _responseStatus,
    );
    if (result.failure == PharmacyProfileFailure.unauthorized ||
        result.failure == PharmacyProfileFailure.missingSession) {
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

      final knownIds = _requests.map((request) => request.id).toSet();
      for (final response in result.requests) {
        final request = PharmacyRequest.fromResponse(response);
        if (knownIds.add(request.id)) {
          _requests.add(request);
        }
      }
      _currentPage = result.page;
      _hasNextPage = result.hasNextPage;
      _initialFailure = null;
      _loadMoreFailure = null;
    });
  }

  Widget _errorState({required bool initial}) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              context.tr('requestsLoadFailed'),
              textAlign: TextAlign.center,
              style: AppTextConstants.bodyStyle(
                context,
              ).copyWith(color: AppColors.grey),
            ),
            TextButton.icon(
              onPressed: () => _loadPage(reset: initial),
              icon: const Icon(Icons.refresh),
              label: Text(context.tr('retry')),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openFilter() async {
    var selectedSort = _sort;
    var selectedResponseStatus = _responseStatus;

    final filters = await showDialog<({String sort, String responseStatus})>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const AppText(text: 'filterRequests'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppText(
                  text: 'sortBy',
                  style: AppTextConstants.subheadingStyle(context),
                ),
                ...['latest', 'oldest'].map(
                  (value) => RadioListTile<String>(
                    value: value,
                    groupValue: selectedSort,
                    activeColor: AppColors.primary,
                    contentPadding: EdgeInsets.zero,
                    title: AppText(text: value),
                    onChanged: (newValue) =>
                        setDialogState(() => selectedSort = newValue!),
                  ),
                ),
                const Divider(),
                AppText(
                  text: 'responseStatus',
                  style: AppTextConstants.subheadingStyle(context),
                ),
                ...['all', 'responded', 'notresponded'].map(
                  (value) => RadioListTile<String>(
                    value: value,
                    groupValue: selectedResponseStatus,
                    activeColor: AppColors.primary,
                    contentPadding: EdgeInsets.zero,
                    title: AppText(text: value),
                    onChanged: (newValue) => setDialogState(
                      () => selectedResponseStatus = newValue!,
                    ),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const AppText(text: 'cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop((
                sort: selectedSort,
                responseStatus: selectedResponseStatus,
              )),
              child: const AppText(text: 'apply', color: Colors.white),
            ),
          ],
        ),
      ),
    );

    if (!mounted || filters == null) {
      return;
    }
    if (_sort == filters.sort && _responseStatus == filters.responseStatus) {
      return;
    }
    setState(() {
      _sort = filters.sort;
      _responseStatus = filters.responseStatus;
    });
    await _loadPage(reset: true);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8),
          child: Row(
            children: [
              Expanded(
                child: AppText(
                  text: 'requestsHistory',
                  style: AppTextConstants.headingStyle(
                    context,
                  ).copyWith(fontSize: 24, color: AppColors.primary),
                ),
              ),
              IconButton(
                onPressed: _openFilter,
                tooltip: context.tr('filterRequests'),
                icon: const Icon(Icons.filter_list),
                color: AppColors.primary,
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Expanded(
          child: RefreshIndicator(
            onRefresh: () => _loadPage(reset: true),
            child: _isLoadingInitial && _requests.isEmpty
                ? ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: const [
                      SizedBox(
                        height: 220,
                        child: Center(child: CircularProgressIndicator()),
                      ),
                    ],
                  )
                : _initialFailure != null && _requests.isEmpty
                ? ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: [
                      SizedBox(height: 220, child: _errorState(initial: true)),
                    ],
                  )
                : _requests.isEmpty
                ? ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: [
                      SizedBox(
                        height: 220,
                        child: Center(
                          child: Text(
                            context.tr('noRecentOrders'),
                            style: AppTextConstants.bodyStyle(
                              context,
                            ).copyWith(color: AppColors.grey),
                          ),
                        ),
                      ),
                    ],
                  )
                : ListView.builder(
                    controller: _scrollController,
                    physics: const AlwaysScrollableScrollPhysics(),
                    itemCount:
                        1 +
                        (_isLoadingMore || _loadMoreFailure != null ? 1 : 0),
                    itemBuilder: (context, index) {
                      if (index == 0) {
                        return PharmacyRequestsWidget(
                          initialRequests: _requests,
                          showHeader: false,
                        );
                      }
                      if (_loadMoreFailure != null) {
                        return SizedBox(
                          height: 110,
                          child: _errorState(initial: false),
                        );
                      }
                      return const Padding(
                        padding: EdgeInsets.all(16),
                        child: Center(child: CircularProgressIndicator()),
                      );
                    },
                  ),
          ),
        ),
      ],
    );
  }
}
