import 'dart:async';
import 'dart:convert';

import 'package:dawak/network/base_api.dart';
import 'package:dawak/storage/auth_session_storage.dart';
import 'package:dawak/viewmodels/pharmacy_viewmodel.dart';
import 'package:dawak/views/pharmacy/pharmacy_main_requests_page.dart';
import 'package:dawak/views/pharmacy/pharmacy_requests_widget.dart';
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

  testWidgets('starts with an empty list and displays streamed requests', (
    tester,
  ) async {
    final requests = StreamController<List<PharmacyRequest>>();
    addTearDown(requests.close);
    tester.view.physicalSize = const Size(465, 1500);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final requestUris = <Uri>[];
    final viewModel = PharmacyViewModel(
      api: BaseApi(
        client: MockClient((request) async {
          expect(request.method, 'GET');
          expect(request.headers['Authorization'], 'Bearer access-token');
          if (request.url.path == '/data-lists/pharmacy-requests') {
            requestUris.add(request.url);
            expect(request.url.queryParameters, {'page': '1', 'limit': '10'});
            return http.Response(
              jsonEncode({
                'success': true,
                'message': 'Pharmacy requests retrieved successfully.',
                'insights': {
                  'total': 92,
                  'responded': 70,
                  'waiting_for_reply': 22,
                },
                'requests': <Map<String, dynamic>>[],
                'pagination': {
                  'page': 1,
                  'limit': 10,
                  'total': 0,
                  'totalPages': 0,
                  'hasNextPage': false,
                  'hasPreviousPage': false,
                },
              }),
              200,
            );
          }
          expect(request.url.path, '/pharmacy/profile');
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'id': 'pharmacy-id',
                'name': 'Test Pharmacy',
                'email': 'pharmacy@example.com',
                'phone': '01234567890',
                'address': '123 Market Street',
                'status': 'active',
              },
            }),
            200,
          );
        }),
      ),
      sessionStorage: _MemoryAuthSessionStorage(),
    );
    addTearDown(viewModel.dispose);

    await tester.pumpWidget(
      EasyLocalization(
        supportedLocales: const [Locale('en'), Locale('ar')],
        path: 'assets/translations',
        fallbackLocale: const Locale('en'),
        startLocale: const Locale('ar'),
        child: Builder(
          builder: (context) => MaterialApp(
            locale: context.locale,
            supportedLocales: context.supportedLocales,
            localizationsDelegates: context.localizationDelegates,
            home: Scaffold(
              body: PharmacyMainRequestsPage(
                requestStream: requests.stream,
                viewModel: viewModel,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(requestUris, hasLength(1));
    expect(find.text('أحدث الطلبات (0 جديدة)'), findsOneWidget);
    expect(find.text('Test Pharmacy'), findsOneWidget);
    expect(find.text('123 Market Street'), findsOneWidget);
    expect(find.text('92'), findsOneWidget);
    expect(find.text('70'), findsOneWidget);
    expect(find.text('22'), findsOneWidget);
    final totalCardHeight = tester
        .getRect(
          find
              .ancestor(of: find.text('92'), matching: find.byType(Container))
              .first,
        )
        .height;
    expect(
      tester
          .getRect(
            find
                .ancestor(of: find.text('70'), matching: find.byType(Container))
                .first,
          )
          .height,
      totalCardHeight,
    );
    expect(
      tester
          .getRect(
            find
                .ancestor(of: find.text('22'), matching: find.byType(Container))
                .first,
          )
          .height,
      totalCardHeight,
    );
    expect(find.text('غير متصل'), findsOneWidget);
    expect(find.text('إعادة المحاولة'), findsOneWidget);
    expect(find.text('قيد الرد'), findsNothing);
    expect(find.byType(AlertDialog), findsNothing);

    await tester.drag(find.byType(SingleChildScrollView), const Offset(0, 300));
    await tester.pumpAndSettle();
    expect(requestUris, hasLength(2));

    requests.add([
      const PharmacyRequest(
        id: 'incoming-request',
        medicineNameKey: 'concorName',
        detailsKey: 'tabletPack',
        receivedMinutesAgo: 0,
        responseMinutesRemaining: 5,
        availablePharmacies: 0,
        isNew: true,
        medicineName: 'Augmentin 1g',
      ),
      const PharmacyRequest(
        id: 'image-request',
        medicineNameKey: '',
        detailsKey: '',
        receivedMinutesAgo: 0,
        responseMinutesRemaining: 0,
        availablePharmacies: 0,
        imageUrl: 'https://example.com/request.jpg',
      ),
      const PharmacyRequest(
        id: 'responded-request',
        medicineNameKey: '',
        detailsKey: '',
        receivedMinutesAgo: 0,
        responseMinutesRemaining: 0,
        availablePharmacies: 0,
        medicineName: 'Responded medicine',
        hasResponded: true,
      ),
    ]);
    await tester.pump();
    await tester.pump();

    expect(find.text('أحدث الطلبات (2 جديدة)'), findsOneWidget);
    expect(find.text('Augmentin 1g'), findsOneWidget);
    expect(find.text('رقم الطلب: incoming-request'), findsNothing);
    expect(find.byType(TextField), findsNothing);
    expect(find.byType(AlertDialog), findsNothing);

    expect(
      find.byKey(const ValueKey('expand-request-image-request')),
      findsOneWidget,
    );
    expect(find.byType(Image), findsWidgets);
    expect(find.text('Responded medicine'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('unavailable-request-responded-request')),
      findsNothing,
    );

    await tester.tap(
      find.byKey(const ValueKey('expand-request-responded-request')),
    );
    await tester.pumpAndSettle();
    expect(find.text('لقد ردت بالفعل على هذا الطلب.'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('submit-response-responded-request')),
      findsNothing,
    );
    await tester.tap(
      find.byKey(const ValueKey('collapse-request-responded-request')),
    );
    await tester.pumpAndSettle();

    await tester.tap(
      find.byKey(const ValueKey('expand-request-incoming-request')),
    );
    await tester.pumpAndSettle();

    expect(find.byType(TextField), findsNWidgets(3));
    expect(find.text('رقم الطلب: incoming-request'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('collapse-request-incoming-request')),
      findsOneWidget,
    );
    await tester.tap(
      find.byKey(const ValueKey('collapse-request-incoming-request')),
    );
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsNothing);
    expect(tester.takeException(), isNull);
  });
}

class _MemoryAuthSessionStorage implements AuthSessionStorage {
  @override
  Future<String?> readAccessToken() async => 'access-token';

  @override
  Future<String?> readRefreshToken() async => null;

  @override
  Future<String?> readUserId() async => 'pharmacy-id';

  @override
  Future<String?> readUserType() async => 'pharmacy';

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
