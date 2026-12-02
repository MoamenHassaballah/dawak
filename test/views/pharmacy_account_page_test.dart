import 'package:dawak/storage/auth_session_storage.dart';
import 'package:dawak/views/pharmacy/pharmacy_account_page.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
  });

  testWidgets('pharmacy account shows the status saved from login', (
    tester,
  ) async {
    await tester.pumpWidget(
      EasyLocalization(
        supportedLocales: const [Locale('en'), Locale('ar')],
        path: 'assets/translations',
        fallbackLocale: const Locale('en'),
        startLocale: const Locale('en'),
        child: Builder(
          builder: (context) => MaterialApp(
            locale: context.locale,
            supportedLocales: context.supportedLocales,
            localizationsDelegates: context.localizationDelegates,
            home: Scaffold(
              body: PharmacyAccountPage(sessionStorage: _FakeSessionStorage()),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Al Nile Pharmacy'), findsNWidgets(2));
    expect(find.text('Account status: Pending review'), findsOneWidget);
  });
}

class _FakeSessionStorage implements AuthSessionStorage {
  @override
  Future<String?> readAccessToken() async => 'token';

  @override
  Future<String?> readRefreshToken() async => null;

  @override
  Future<String?> readUserId() async => 'pharmacy-id';

  @override
  Future<String?> readUserType() async => 'pharmacy';

  @override
  Future<String?> readFirstName() async => 'Al Nile Pharmacy';

  @override
  Future<String?> readAccountStatus() async => 'pending';

  @override
  Future<void> clearSession() async {}

  @override
  Future<void> saveSession({
    required String accessToken,
    required String? refreshToken,
    required String userId,
    required String userType,
    required String? firstName,
    required String? accountStatus,
  }) async {}
}
