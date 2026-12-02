import 'dart:convert';

import 'package:dawak/network/base_api.dart';
import 'package:dawak/storage/auth_session_storage.dart';
import 'package:dawak/views/pharmacy/pharmacy_account_page.dart';
import 'package:dawak/viewmodels/pharmacy_viewmodel.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
  });

  testWidgets('pharmacy account loads and displays profile API data', (
    tester,
  ) async {
    final sessionStorage = _FakeSessionStorage();
    final viewModel = PharmacyViewModel(
      api: BaseApi(
        client: MockClient((request) async {
          expect(request.method, 'GET');
          expect(request.url.path, '/pharmacy/profile');
          expect(request.headers['Authorization'], 'Bearer token');
          expect(request.body, isEmpty);
          return http.Response.bytes(
            utf8.encode(jsonEncode(_profileResponse)),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }),
      ),
      sessionStorage: sessionStorage,
    );
    addTearDown(viewModel.dispose);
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
              body: PharmacyAccountPage(
                sessionStorage: sessionStorage,
                viewModel: viewModel,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('صيدليتي'), findsNWidgets(2));
    expect(find.text('Account status: Active'), findsOneWidget);
    expect(find.text('test_ph@gmail.com'), findsOneWidget);
    expect(find.text('0123456789'), findsOneWidget);
    expect(
      find.text(
        'Apple Inc. - Infinite Loop Campus, 1 Infinite Loop, كوبرتينو, Santa Clara County, CA, الولايات المتحدة',
      ),
      findsOneWidget,
    );
  });
}

final _profileResponse = {
  'success': true,
  'message': 'Pharmacy profile retrieved successfully.',
  'data': {
    'created_at': '2026-11-27T22:30:23.588007+00:00',
    'last_modified': null,
    'name': 'صيدليتي',
    'description': null,
    'email': 'test_ph@gmail.com',
    'image': null,
    'phone': '0123456789',
    'address':
        'Apple Inc. - Infinite Loop Campus, 1 Infinite Loop, كوبرتينو, Santa Clara County, CA, الولايات المتحدة',
    'latitude': 37.33233141,
    'longitude': -122.0312186,
    'status': 'active',
    'legal_docs': null,
    'links': null,
    'id': '84d4b8db-3c0d-4e16-8749-f531ccfee710',
  },
};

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
