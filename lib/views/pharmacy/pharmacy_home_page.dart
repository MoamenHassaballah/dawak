import 'package:dawak/network/one_signal_service.dart';
import 'package:dawak/storage/auth_session_storage.dart';
import 'package:dawak/views/pharmacy/pharmacy_account_page.dart';
import 'package:dawak/views/pharmacy/pharmacy_main_requests_page.dart';
import 'package:dawak/views/pharmacy/pharmacy_requests_history_page.dart';
import 'package:dawak/views/views_constants/app_colors.dart';
import 'package:dawak/views/views_constants/app_text_constants.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

class PharmacyHomePage extends StatefulWidget {
  const PharmacyHomePage({super.key, this.sessionStorage});

  final AuthSessionStorage? sessionStorage;

  @override
  State<PharmacyHomePage> createState() => _PharmacyHomePageState();
}

class _PharmacyHomePageState extends State<PharmacyHomePage> {
  int _currentIndex = 0;

  late final AuthSessionStorage _sessionStorage;
  @override
  void initState() {
    super.initState();
    _lastNotificationClickVersion =
        OneSignalService.notificationClickVersion.value;
    OneSignalService.notificationClickVersion.addListener(
      _handleNotificationClick,
    );
    _sessionStorage = widget.sessionStorage ?? SecureAuthSessionStorage();
    _connectToOneSignal();
  }

  int _lastNotificationClickVersion = 0;

  void _handleNotificationClick() {
    final clickVersion = OneSignalService.notificationClickVersion.value;
    if (clickVersion <= _lastNotificationClickVersion) {
      return;
    }
    _lastNotificationClickVersion = clickVersion;
    if (_currentIndex != 0 && mounted) {
      setState(() => _currentIndex = 0);
    }
  }

  @override
  void dispose() {
    OneSignalService.notificationClickVersion.removeListener(
      _handleNotificationClick,
    );
    super.dispose();
  }

  Future<void> _connectToOneSignal() async {
    final userId = await _sessionStorage.readUserId();
    if (userId != null) {
      await OneSignalService.identifyUser(
        userId: userId,
        accountType: 'pharmacy',
      );
    } else {
      debugPrint("user id not found to init onesignal");
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: switch (_currentIndex) {
          0 => PharmacyMainRequestsPage(
            onHistoryTap: () => setState(() {
              _currentIndex = 1;
            }),
          ),
          1 => const PharmacyRequestsHistoryPage(),
          2 => const PharmacyAccountPage(),
          _ => const SizedBox.shrink(),
        },
      ),
      bottomNavigationBar: BottomNavigationBar(
        type: .fixed,
        onTap: (value) {
          setState(() {
            _currentIndex = value;
          });
        },
        items: [
          BottomNavigationBarItem(
            label: context.tr("home"),
            icon: Icon(Icons.home_outlined, size: _currentIndex == 0 ? 30 : 25),
          ),
          BottomNavigationBarItem(
            label: context.tr("requestsHistory"),
            icon: Icon(
              Icons.receipt_long_outlined,
              size: _currentIndex == 1 ? 30 : 25,
            ),
          ),
          BottomNavigationBarItem(
            label: context.tr("myAccount"),
            icon: Icon(
              Icons.person_2_outlined,
              size: _currentIndex == 2 ? 30 : 25,
            ),
          ),
        ],
        currentIndex: _currentIndex,
        backgroundColor: Colors.white,

        selectedLabelStyle: AppTextConstants.subheadingStyle(
          context,
        ).copyWith(fontSize: 12),
        unselectedLabelStyle: AppTextConstants.bodyStyle(
          context,
        ).copyWith(fontSize: 10),
      ),
    );
  }
}
