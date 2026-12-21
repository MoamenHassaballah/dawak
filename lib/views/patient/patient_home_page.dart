import 'package:dawak/network/one_signal_service.dart';
import 'package:dawak/storage/auth_session_storage.dart';
import 'package:dawak/views/views_constants/app_colors.dart';
import 'package:dawak/views/views_constants/app_text_constants.dart';
import 'package:dawak/views/patient/patient_my_account_page.dart';
import 'package:dawak/views/patient/patient_pharmacies_page.dart';
import 'package:dawak/views/patient/patient_request_page.dart';
import 'package:dawak/views/patient/patient_requests_history_page.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

class PatientHomePage extends StatefulWidget {
  const PatientHomePage({super.key, this.sessionStorage});

  final AuthSessionStorage? sessionStorage;

  @override
  State<PatientHomePage> createState() => _PatientHomePageState();
}

class _PatientHomePageState extends State<PatientHomePage> {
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
        accountType: 'patient',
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
          0 => PatientRequestPage(
            onOpenPharmacies: () => setState(() => _currentIndex = 1),
            onOpenRequestsHistory: () => setState(() => _currentIndex = 2),
          ),
          1 => PatientPharmaciesPage(
            onBack: () => setState(() => _currentIndex = 0),
          ),
          2 => const PatientRequestsHistoryPage(),
          3 => const PatientMyAccountPage(),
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
            label: context.tr("pharmacies"),
            icon: Icon(
              Icons.local_pharmacy_outlined,
              size: _currentIndex == 1 ? 30 : 25,
            ),
          ),
          BottomNavigationBarItem(
            label: context.tr("requestsHistory"),
            icon: Icon(
              Icons.receipt_long_outlined,
              size: _currentIndex == 2 ? 30 : 25,
            ),
          ),
          BottomNavigationBarItem(
            label: context.tr("myAccount"),
            icon: Icon(
              Icons.person_2_outlined,
              size: _currentIndex == 3 ? 30 : 25,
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
