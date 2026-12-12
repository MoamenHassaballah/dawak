import 'package:dawak/extensions/context_ext.dart';
import 'package:dawak/models/pharmacy_page.dart';
import 'package:dawak/network/api_endpoints.dart';
import 'package:dawak/network/base_api.dart';
import 'package:dawak/views/authentication/login_screen.dart';
import 'package:dawak/views/views_constants/app_colors.dart';
import 'package:dawak/views/views_constants/app_text_constants.dart';
import 'package:dawak/views/widgets/app_text.dart';
import 'package:dawak/views/widgets/pharmacy_widget.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

class GuestHomePage extends StatefulWidget {
  const GuestHomePage({super.key, required this.onBrowsePharmacies, this.api});

  final VoidCallback onBrowsePharmacies;
  final BaseApi? api;

  @override
  State<StatefulWidget> createState() => _GuestHomePageState();
}

class _GuestHomePageState extends State<GuestHomePage> {
  static const _pageSize = 3;

  final List<PharmacyListItem> _pharmacies = [];
  late final BaseApi _api;
  late final bool _ownsApi;
  bool _isLoading = true;
  String? _errorKey;

  @override
  void initState() {
    super.initState();
    _ownsApi = widget.api == null;
    _api = widget.api ?? BaseApi();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _loadFirstPage();
      }
    });
  }

  @override
  void dispose() {
    if (_ownsApi) {
      _api.close();
    }
    super.dispose();
  }

  Future<void> _loadFirstPage() async {
    setState(() {
      _isLoading = true;
      _errorKey = null;
    });

    late PharmacyPageResponse pageResponse;
    String? errorKey;
    try {
      final endpoint = Uri(
        path: ApiEndpoints.pharmacies,
        queryParameters: {'page': '1', 'limit': '$_pageSize'},
      ).toString();
      final response = await _api.get(endpoint);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        debugPrint('Could not load pharmacies: HTTP ${response.statusCode}.');
        errorKey = 'pharmaciesLoadFailed';
      } else {
        pageResponse = PharmacyPageResponse.fromResponse(response);
        if (pageResponse.page != 1) {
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

    if (!mounted) {
      return;
    }
    setState(() {
      _isLoading = false;
      _errorKey = errorKey;
      if (errorKey == null) {
        _pharmacies
          ..clear()
          ..addAll(pageResponse.pharmacies);
      }
    });
  }

  Widget _buildPharmacyList() {
    if (_isLoading) {
      return const Padding(
        padding: EdgeInsets.all(24),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (_errorKey != null) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppText(text: _errorKey!, color: AppColors.grey),
              TextButton(
                onPressed: _loadFirstPage,
                child: AppText(text: 'retry'),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.builder(
      itemCount: _pharmacies.length,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemBuilder: (context, index) {
        final pharmacy = _pharmacies[index];
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 16),
          child: PharmacyWidget(
            key: ValueKey(pharmacy.id),
            name: pharmacy.name,
            address: pharmacy.address,
            phone: pharmacy.phone,
            imageUrl: pharmacy.imageUrl,
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Row(
                    mainAxisAlignment: .spaceAround,
                    spacing: 10,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: .start,
                          children: [
                            const SizedBox(height: 40),
                            AppText(
                              text: "welcomeHeader",
                              style: AppTextConstants.headingStyle(
                                context,
                              ).copyWith(fontSize: 20),
                            ),
                            AppText(
                              text: "welcomeHeaderSubtitle",
                              style: AppTextConstants.bodyStyle(
                                context,
                              ).copyWith(fontSize: 15),
                            ),
                            const SizedBox(height: 12),
                            ElevatedButton(
                              onPressed: widget.onBrowsePharmacies,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.primary,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadiusGeometry.circular(
                                    8,
                                  ),
                                ),
                              ),
                              child: AppText(
                                text: "browsePharmacies",
                                color: Colors.white,
                                style: AppTextConstants.subheadingStyle(
                                  context,
                                ).copyWith(fontSize: 15),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: Image.asset("assets/images/guest_home_icon.png"),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 32),

                Container(
                  height: 6,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        Color(0xFF006C51),
                        Color(0xFF8CF3CC),
                        Color(0xFF006C51),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 32),

                Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Row(
                    crossAxisAlignment: .center,
                    mainAxisAlignment: .spaceBetween,
                    children: [
                      AppText(
                        text: "discoverPharmacies",
                        style: AppTextConstants.headingStyle(
                          context,
                        ).copyWith(fontSize: 20),
                      ),

                      TextButton.icon(
                        onPressed: widget.onBrowsePharmacies,
                        label: AppText(text: "viewAll"),
                        icon: Icon(Icons.arrow_forward_ios_outlined),
                        iconAlignment: .end,
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 16),

                _buildPharmacyList(),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Container(
            width: double.infinity,
            height: 67,
            decoration: BoxDecoration(
              color: AppColors.primary,
              borderRadius: BorderRadius.circular(12),
            ),
            padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                Expanded(
                  child: AppText(
                    text: "registerAndOrderBanner",
                    maxLines: 2,
                    color: Colors.white,
                    style: AppTextConstants.headingStyle(
                      context,
                    ).copyWith(fontSize: 20),
                  ),
                ),
                const SizedBox(width: 16),
                InkWell(
                  onTap: () => context.push(const LoginScreen()),
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [
                          Color(0xFF006C51),
                          Color(0xFF79C8AD),
                          Color(0xFF006C51),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: AppText(
                      text: "registerNow",
                      color: Colors.white,
                      style: AppTextConstants.headingStyle(
                        context,
                      ).copyWith(fontSize: 18),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
