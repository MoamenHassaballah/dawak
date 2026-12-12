import 'dart:convert';

import 'package:dawak/network/base_api.dart';
import 'package:dawak/views/guest/guest_main_page.dart';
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

  testWidgets('browse and view all open pharmacies tab', (tester) async {
    final requests = <Uri>[];
    final api = BaseApi(
      client: MockClient((request) async {
        requests.add(request.url);
        final page = int.parse(request.url.queryParameters['page']!);
        final limit = int.parse(request.url.queryParameters['limit']!);
        final pharmacies = List.generate(
          limit,
          (index) => _pharmacy('page-$page-$index', 'Pharmacy $page-$index'),
        );
        return http.Response(
          jsonEncode({
            'success': true,
            'pharmacies': pharmacies,
            'pagination': {'page': page, 'hasNextPage': page == 1},
          }),
          200,
        );
      }),
    );
    addTearDown(api.close);

    tester.view.physicalSize = const Size(800, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await _pumpMain(tester, api);
    await tester.pumpAndSettle();

    expect(requests.single.queryParameters, {'page': '1', 'limit': '3'});

    await tester.tap(find.text('Browse Pharmacies'));
    await tester.pumpAndSettle();

    expect(requests.last.queryParameters, {'page': '1', 'limit': '20'});

    await tester.drag(find.byType(ListView), const Offset(0, -10000));
    await tester.pumpAndSettle();

    expect(requests.last.queryParameters, {'page': '2', 'limit': '20'});
    expect(find.text('Pharmacy 2-0'), findsOneWidget);

    await tester.drag(find.byType(ListView), const Offset(0, 10000));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView), const Offset(0, 300));
    await tester.pumpAndSettle();

    expect(requests.last.queryParameters, {'page': '1', 'limit': '20'});
  });
}

Future<void> _pumpMain(WidgetTester tester, BaseApi api) async {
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
          home: GuestMainPage(api: api),
        ),
      ),
    ),
  );
}

Map<String, dynamic> _pharmacy(String id, String name) => {
  'id': id,
  'name': name,
  'address': 'Assiut, Egypt',
  'phone': '+201012345678',
};
