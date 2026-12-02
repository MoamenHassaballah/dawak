import 'package:dawak/views/pharmacy/pharmacy_main_requests_page.dart';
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

  testWidgets('renders dashboard and all request states at phone width', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(465, 1500);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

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
            home: const Scaffold(body: PharmacyMainRequestsPage()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('أحدث الطلبات (2 جديدة)'), findsOneWidget);
    expect(find.text('قيد الرد'), findsOneWidget);
    expect(find.text('نشط'), findsOneWidget);
    expect(find.text('منتهي'), findsOneWidget);
    expect(find.text('لم يتم التوفر حتى الآن'), findsNWidgets(2));
    expect(find.text('تم التوفر'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
