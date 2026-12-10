import 'dart:convert';

import 'package:dawak/network/base_api.dart';
import 'package:dawak/storage/auth_session_storage.dart';
import 'package:dawak/viewmodels/pharmacy_viewmodel.dart';
import 'package:dawak/views/pharmacy/pharmacy_requests_history_page.dart';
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

  testWidgets('loads, paginates, and refreshes pharmacy request history', (
    tester,
  ) async {
    final requestUris = <Uri>[];
    final viewModel = PharmacyViewModel(
      api: BaseApi(
        client: MockClient((request) async {
          expect(request.method, 'GET');
          expect(request.url.path, '/data-lists/pharmacy-requests');
          expect(request.headers['Authorization'], 'Bearer access-token');
          requestUris.add(request.url);
          final page = int.parse(request.url.queryParameters['page']!);
          expect(request.url.queryParameters['limit'], '10');
          final requests = page == 1
              ? List.generate(
                  10,
                  (index) => _request(
                    id: index + 1,
                    name: 'Request ${index + 1}',
                    hasResponded: index == 0,
                  ),
                )
              : [_request(id: 11, name: 'Request 11')];
          return http.Response(
            jsonEncode({
              'success': true,
              'message': 'Pharmacy requests retrieved successfully.',
              if (page == 1)
                'insights': {
                  'total': 92,
                  'responded': 70,
                  'waiting_for_reply': 22,
                },
              'requests': requests,
              'pagination': {
                'page': page,
                'limit': 10,
                'total': 11,
                'totalPages': 2,
                'hasNextPage': page == 1,
                'hasPreviousPage': page > 1,
              },
            }),
            200,
          );
        }),
      ),
      sessionStorage: _MemoryAuthSessionStorage(),
    );
    addTearDown(viewModel.dispose);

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
              body: PharmacyRequestsHistoryPage(viewModel: viewModel),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(requestUris, hasLength(1));
    expect(requestUris.first.queryParameters, {'page': '1', 'limit': '10'});
    expect(find.text('Requests History'), findsOneWidget);
    expect(find.text('Request 1'), findsOneWidget);
    expect(find.text('Responded'), findsOneWidget);
    expect(
      find.text('You have already responded to this request.'),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('unavailable-request-1')), findsNothing);
    expect(find.byKey(const ValueKey('unavailable-request-2')), findsOneWidget);

    await tester.drag(find.byType(ListView), const Offset(0, -10000));
    await tester.pumpAndSettle();
    expect(requestUris, hasLength(2));
    expect(requestUris.last.queryParameters, {'page': '2', 'limit': '10'});
    expect(find.text('Request 11'), findsOneWidget);

    await tester.drag(find.byType(ListView), const Offset(0, 10000));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView), const Offset(0, 300));
    await tester.pumpAndSettle();
    expect(requestUris, hasLength(3));
    expect(requestUris.last.queryParameters, {'page': '1', 'limit': '10'});
  });
}

Map<String, dynamic> _request({
  required int id,
  required String name,
  bool hasResponded = false,
}) => {
  'id': id,
  'created_at': '2026-12-10T08:30:00Z',
  'name': name,
  'image': null,
  'status': 'pending',
  'has_responded': hasResponded,
};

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
