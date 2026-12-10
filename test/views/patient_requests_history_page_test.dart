import 'dart:async';
import 'dart:convert';

import 'package:dawak/network/base_api.dart';
import 'package:dawak/storage/auth_session_storage.dart';
import 'package:dawak/viewmodels/patient_requests_repository.dart';
import 'package:dawak/views/patient/patient_requests_history_page.dart';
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

  testWidgets(
    'loads history pages and streams responses into request details',
    (tester) async {
      final requestUris = <Uri>[];
      final api = BaseApi(
        client: MockClient((request) async {
          expect(request.headers['Authorization'], 'Bearer access-token');
          requestUris.add(request.url);
          final page = int.parse(request.url.queryParameters['page']!);
          expect(request.url.queryParameters.containsKey('today'), isFalse);

          final requests = page == 1
              ? List.generate(
                  20,
                  (index) => _request(
                    id: index + 3,
                    name: 'Request ${index + 3}',
                    responses: index == 0 ? [_response(1, 'Al Shifa')] : [],
                  ),
                )
              : [_request(id: 23, name: 'Page two request', responses: [])];

          return http.Response(
            jsonEncode({
              'success': true,
              'message': 'Requests retrieved successfully.',
              'requests': requests,
              'pagination': {
                'page': page,
                'limit': 20,
                'total': 21,
                'totalPages': 2,
                'hasNextPage': page == 1,
                'hasPreviousPage': page > 1,
              },
            }),
            200,
          );
        }),
      );
      final repository = PatientRequestsRepository(
        api: api,
        sessionStorage: _MemoryAuthSessionStorage(),
      );
      addTearDown(repository.dispose);
      final responseEvents = StreamController<Map<String, dynamic>>.broadcast();
      addTearDown(responseEvents.close);

      tester.view.physicalSize = const Size(800, 900);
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
                body: PatientRequestsHistoryPage(
                  requestsRepository: repository,
                  responseStream: responseEvents.stream,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(requestUris, hasLength(1));
      expect(requestUris.first.path, '/data-lists/requests');
      expect(requestUris.first.queryParameters, {'page': '1', 'limit': '20'});
      expect(find.text('Requests History'), findsOneWidget);
      expect(find.text('Request 3'), findsOneWidget);

      await tester.drag(find.byType(ListView), const Offset(0, 300));
      await tester.pumpAndSettle();
      expect(requestUris, hasLength(2));
      expect(requestUris.last.queryParameters, {'page': '1', 'limit': '20'});

      await tester.tap(find.byKey(const ValueKey('history-request-3')));
      await tester.pumpAndSettle();
      expect(find.text('Request details'), findsOneWidget);
      expect(find.text('Pharmacy replies (1)'), findsOneWidget);
      expect(find.text('Al Shifa'), findsOneWidget);

      responseEvents.add({
        'id': 2,
        'request_id': 3,
        'created_at': '2026-12-10T09:30:00Z',
        'status': true,
        'price': 55,
        'amount': 2,
        'notes': 'Available. Delivery possible.',
        'pharmacy': {
          'id': 'pharmacy-2',
          'name': 'El Ezaby',
          'phone': '+201009876543',
          'address': 'Assiut, Egypt',
          'latitude': 27.185,
          'longitude': 31.19,
        },
      });
      await tester.pumpAndSettle();
      expect(find.text('Pharmacy replies (2)'), findsOneWidget);
      expect(find.text('El Ezaby'), findsOneWidget);
      expect(
        find.textContaining('Available. Delivery possible.'),
        findsOneWidget,
      );

      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      await tester.drag(find.byType(ListView), const Offset(0, -10000));
      await tester.pumpAndSettle();

      expect(requestUris, hasLength(3));
      expect(requestUris.last.queryParameters, {'page': '2', 'limit': '20'});
      await tester.scrollUntilVisible(
        find.text('Page two request'),
        500,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.text('Page two request'), findsOneWidget);
    },
  );
}

Map<String, dynamic> _request({
  required int id,
  required String name,
  required List<Map<String, dynamic>> responses,
}) => {
  'id': id,
  'created_at': '2026-12-10T08:30:00Z',
  'name': name,
  'image': null,
  'status': 'pending',
  'patient_id': 'patient-id',
  'visited_pharmacies': <String>[],
  'responses': responses,
};

Map<String, dynamic> _response(int id, String pharmacyName) => {
  'id': id,
  'created_at': '2026-12-10T09:00:00Z',
  'status': true,
  'price': 50,
  'amount': 2,
  'notes': 'Available in stock.',
  'pharmacy_id': 'pharmacy-$id',
  'pharmacy': {
    'id': 'pharmacy-$id',
    'name': pharmacyName,
    'phone': '+201001234567',
    'address': 'Assiut, Egypt',
    'latitude': 27.18096,
    'longitude': 31.18368,
  },
};

class _MemoryAuthSessionStorage implements AuthSessionStorage {
  @override
  Future<String?> readAccessToken() async => 'access-token';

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
