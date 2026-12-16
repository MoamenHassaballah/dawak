import 'dart:async';
import 'dart:convert';

import 'package:dawak/network/base_api.dart';
import 'package:dawak/network/one_signal_service.dart';
import 'package:dawak/storage/auth_session_storage.dart';
import 'package:dawak/viewmodels/patient_viewmodel.dart';
import 'package:dawak/viewmodels/patient_requests_repository.dart';
import 'package:dawak/views/patient/patient_request_page.dart';
import 'package:dawak/views/widgets/patient_request_widget.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
  });

  testWidgets('loads the greeting and submits requests from both actions', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final previousImagePickerPlatform = ImagePickerPlatform.instance;
    final imagePickerPlatform = _FakeImagePickerPlatform(
      XFile.fromData(
        base64Decode(
          'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+j65sAAAAASUVORK5CYII=',
        ),
        mimeType: 'image/png',
      ),
    );
    ImagePickerPlatform.instance = imagePickerPlatform;
    addTearDown(
      () => ImagePickerPlatform.instance = previousImagePickerPlatform,
    );

    var createRequestCount = 0;
    var todayRequestLoadCount = 0;
    var pharmaciesNavigationCount = 0;
    var historyNavigationCount = 0;
    final responses = StreamController<Map<String, dynamic>>.broadcast();
    addTearDown(responses.close);
    final viewModel = PatientViewModel(
      api: BaseApi(
        client: MockClient((request) async {
          expect(request.headers['Authorization'], 'Bearer access-token');
          if (request.method == 'GET') {
            if (request.url.path == '/patient/profile') {
              return http.Response(
                jsonEncode({
                  'success': true,
                  'data': {
                    'name': 'Updated Patient',
                    'email': 'patient@example.com',
                    'phone': '01234567890',
                  },
                }),
                200,
              );
            }

            expect(request.url.path, '/data-lists/requests');
            expect(request.url.queryParameters, {
              'today': 'true',
              'page': '1',
              'limit': '20',
            });
            return http.Response(
              jsonEncode({
                'success': true,
                'requests': [],
                'pagination': {
                  'page': 1,
                  'limit': 20,
                  'total': 0,
                  'totalPages': 0,
                  'hasNextPage': false,
                  'hasPreviousPage': false,
                },
              }),
              200,
            );
          }

          expect(request.method, 'POST');
          expect(request.url.path, '/requests/create');
          expect(jsonDecode(request.body), {'name': 'Panadol'});
          createRequestCount++;
          return http.Response.bytes(
            utf8.encode(
              jsonEncode({
                'success': true,
                'message': 'تم إنشاء طلب الدواء بنجاح.',
                'request': {
                  'id': createRequestCount,
                  'created_at': '2026-12-02T12:45:48.766624+00:00',
                  'name': 'Panadol',
                  'image': null,
                  'status': 'pending',
                  'patient_id': 'patient-id',
                  'visited_pharmacies': [],
                },
              }),
            ),
            201,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }),
      ),
      sessionStorage: _MemoryAuthSessionStorage(),
    );
    addTearDown(viewModel.dispose);
    final requestsRepository = PatientRequestsRepository(
      api: BaseApi(
        client: MockClient((request) async {
          expectSync(request.headers['Authorization'], 'Bearer access-token');
          expectSync(request.url.path, '/data-lists/requests');
          expectSync(request.url.queryParameters, {
            'today': 'true',
            'page': '1',
            'limit': '20',
          });
          todayRequestLoadCount++;
          return http.Response(
            jsonEncode({
              'success': true,
              'requests': [],
              'pagination': {
                'page': 1,
                'limit': 20,
                'total': 0,
                'totalPages': 0,
                'hasNextPage': false,
                'hasPreviousPage': false,
              },
            }),
            200,
          );
        }),
      ),
      sessionStorage: _MemoryAuthSessionStorage(),
    );
    addTearDown(requestsRepository.dispose);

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
              body: PatientRequestPage(
                viewModel: viewModel,
                requestsRepository: requestsRepository,
                responseStream: responses.stream,
                sessionStorage: _MemoryAuthSessionStorage(),
                onOpenPharmacies: () => pharmaciesNavigationCount++,
                onOpenRequestsHistory: () => historyNavigationCount++,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(todayRequestLoadCount, 1);
    OneSignalService.notificationClickVersion.value++;
    await tester.pumpAndSettle();
    expect(todayRequestLoadCount, 2);

    expect(find.text('Hello, Updated Patient 👋'), findsOneWidget);
    expect(find.text('Disconnected'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
    expect(find.byType(PatientRequestWidget), findsNothing);
    expect(find.text('No recent requests yet.'), findsOneWidget);

    await tester.tap(find.text('View all'));
    await tester.pump();
    expect(historyNavigationCount, 1);
    await tester.tap(find.text('Nearest pharmacy'));
    await tester.pump();
    expect(pharmaciesNavigationCount, 1);

    await tester.drag(find.byType(SingleChildScrollView), const Offset(0, 300));
    await tester.pumpAndSettle();
    expect(todayRequestLoadCount, 3);

    await tester.tap(find.text('New prescription'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    await tester.tap(find.text('Take photo'));
    await tester.pumpAndSettle();
    expect(imagePickerPlatform.lastSource, ImageSource.camera);
    expect(find.byType(BottomSheet), findsOneWidget);
    expect(
      find.byKey(const ValueKey('selected-prescription-image')),
      findsOneWidget,
    );
    expect(find.text('Medicine name (optional)'), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('image-picker-actions')),
        matching: find.byType(OutlinedButton),
      ),
      findsNWidgets(2),
    );
    await tester.tap(find.byTooltip('Remove selected image'));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('selected-prescription-image')),
      findsNothing,
    );
    expect(find.text('Medicine name'), findsOneWidget);
    tester.view.viewInsets = const FakeViewPadding(bottom: 350);
    await tester.pumpAndSettle();
    expect(
      tester.getRect(find.byType(TextFormField)).bottom,
      lessThanOrEqualTo(650),
    );
    await tester.tap(find.text('Create request'));
    await tester.pumpAndSettle();
    expect(find.text('Enter a medicine name or add an image.'), findsOneWidget);
    expect(createRequestCount, 0);
    tester.view.viewInsets = const FakeViewPadding(bottom: 0);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), 'Panadol');
    await tester.tap(find.text('Create request'));
    await tester.pumpAndSettle();

    expect(find.text('تم إنشاء طلب الدواء بنجاح.'), findsOneWidget);
    expect(find.byType(PatientRequestWidget), findsOneWidget);
    expect(find.text('Panadol'), findsOneWidget);
    expect(find.text('No recent requests yet.'), findsNothing);

    await tester.tap(find.text('Order now'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), 'Panadol');
    await tester.tap(find.text('Create request'));
    await tester.pumpAndSettle();

    expect(createRequestCount, 2);
    expect(find.byType(PatientRequestWidget), findsNWidgets(2));
    expect(find.text('Panadol'), findsNWidgets(2));

    await tester.tap(find.byKey(const ValueKey('request-card-2')));
    await tester.pumpAndSettle();
    expect(find.text('Request details'), findsOneWidget);
    expect(find.text('Waiting for pharmacy replies'), findsOneWidget);

    responses.add({
      'id': 13,
      'created_at': '2026-12-08T00:11:15.108283+00:00',
      'status': true,
      'price': 150,
      'amount': 2,
      'notes': 'Medicine is available. Ready for pickup.',
      'request_id': 2,
      'pharmacy_id': 'e8e18a73-6074-4673-9a28-dc8bd4ff1c9f',
      'pharmacy': {
        'id': 'e8e18a73-6074-4673-9a28-dc8bd4ff1c9f',
        'name': 'Ph Moa',
      },
    });
    await tester.pumpAndSettle();

    expect(find.text('Pharmacy replies (1)'), findsOneWidget);
    expect(find.text('Ph Moa'), findsOneWidget);
    expect(find.textContaining('150'), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.text('1'), findsOneWidget);
  });
}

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
  Future<String?> readFirstName() async => 'Stale Name';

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

class _FakeImagePickerPlatform extends ImagePickerPlatform {
  _FakeImagePickerPlatform(this.image);

  final XFile image;
  ImageSource? lastSource;

  @override
  Future<XFile?> getImageFromSource({
    required ImageSource source,
    ImagePickerOptions options = const ImagePickerOptions(),
  }) async {
    lastSource = source;
    return image;
  }
}
