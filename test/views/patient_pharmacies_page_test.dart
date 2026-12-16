import 'dart:convert';

import 'package:dawak/network/base_api.dart';
import 'package:dawak/storage/auth_session_storage.dart';
import 'package:dawak/views/patient/patient_pharmacies_page.dart';
import 'package:dawak/views/widgets/app_text.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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

  testWidgets('loads all pharmacies and paginates at the bottom', (
    tester,
  ) async {
    const urlLauncherChannel = MethodChannel('plugins.flutter.io/url_launcher');
    final launchedUrls = <String>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(urlLauncherChannel, (call) async {
          if (call.method == 'launch') {
            launchedUrls.add(
              (call.arguments as Map<Object?, Object?>)['url']! as String,
            );
            return true;
          }
          return false;
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(urlLauncherChannel, null),
    );

    final requests = <Uri>[];
    final api = BaseApi(
      client: MockClient((request) async {
        requests.add(request.url);
        expect(request.headers['Authorization'], 'Bearer test-access-token');
        final page = int.parse(request.url.queryParameters['page']!);
        final search = request.url.queryParameters['search'];

        final pharmacies = search == 'Dawak'
            ? [_pharmacy('dawak', 'Dawak Pharmacy')]
            : page == 1
            ? List.generate(
                20,
                (index) => _pharmacy('page-1-$index', 'Pharmacy $index'),
              )
            : [_pharmacy('page-2', 'Pharmacy on page two')];
        final hasNextPage = search != 'Dawak' && page == 1;

        return http.Response(
          jsonEncode({
            'success': true,
            'message': 'Pharmacies retrieved successfully.',
            'pharmacies': pharmacies,
            'pagination': {
              'page': page,
              'limit': 20,
              'total': pharmacies.length,
              'totalPages': hasNextPage ? 2 : 1,
              'hasNextPage': hasNextPage,
              'hasPreviousPage': page > 1,
            },
          }),
          200,
        );
      }),
    );
    addTearDown(api.close);

    tester.view.physicalSize = const Size(465, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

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
              body: PatientPharmaciesPage(
                onBack: () {},
                api: api,
                sessionStorage: _MemoryAuthSessionStorage(),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(requests, hasLength(1));
    expect(requests.first.path, '/data-lists/pharmacies');
    expect(requests.first.queryParameters, {'page': '1', 'limit': '20'});
    expect(find.text('Pharmacy 0'), findsOneWidget);

    await tester.tap(find.text('Assiut, Egypt').first);
    await tester.pumpAndSettle();
    expect(find.text('Open maps?'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(AppText),
      ),
      findsNWidgets(4),
    );
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(launchedUrls, isEmpty);

    await tester.tap(find.text('Assiut, Egypt').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open maps').last);
    await tester.pumpAndSettle();
    expect(
      Uri.parse(launchedUrls.single).queryParameters['query'],
      '30.123,31.456',
    );

    await tester.tap(find.text('+201012345678').first);
    await tester.pumpAndSettle();
    expect(find.text('Call this pharmacy?'), findsOneWidget);
    await tester.tap(find.text('Call'));
    await tester.pumpAndSettle();
    expect(launchedUrls.last, 'tel:+201012345678');

    await tester.drag(find.byType(ListView), const Offset(0, -10000));
    await tester.pumpAndSettle();

    expect(requests, hasLength(2));
    expect(requests.last.queryParameters, {'page': '2', 'limit': '20'});
    expect(find.text('Pharmacy on page two'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Dawak');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();

    expect(requests.last.queryParameters, {
      'page': '1',
      'limit': '20',
      'search': 'Dawak',
    });
    expect(find.text('Dawak Pharmacy'), findsOneWidget);
  });
}

Map<String, dynamic> _pharmacy(String id, String name) => {
  'id': id,
  'name': name,
  'address': 'Assiut, Egypt',
  'phone': '+201012345678',
  'latitude': 30.123,
  'longitude': 31.456,
};

class _MemoryAuthSessionStorage implements AuthSessionStorage {
  @override
  Future<String?> readAccessToken() async => 'test-access-token';

  @override
  Future<String?> readRefreshToken() async => null;

  @override
  Future<String?> readUserId() async => 'patient-id';

  @override
  Future<String?> readUserType() async => 'patient';

  @override
  Future<String?> readFirstName() async => null;

  @override
  Future<String?> readAccountStatus() async => null;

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
