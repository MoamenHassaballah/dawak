import 'dart:async';

import 'package:dawak/views/pharmacy/pharmacy_main_requests_page.dart';
import 'package:dawak/views/pharmacy/pharmacy_requests_widget.dart';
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

  testWidgets('starts with an empty list and displays streamed requests', (
    tester,
  ) async {
    final requests = StreamController<List<PharmacyRequest>>();
    addTearDown(requests.close);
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
            home: Scaffold(
              body: PharmacyMainRequestsPage(requestStream: requests.stream),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('أحدث الطلبات (0 جديدة)'), findsOneWidget);
    expect(find.text('قيد الرد'), findsNothing);
    expect(find.byType(AlertDialog), findsNothing);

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
    ]);
    await tester.pumpAndSettle();

    expect(find.text('أحدث الطلبات (1 جديدة)'), findsOneWidget);
    expect(find.text('Augmentin 1g'), findsOneWidget);
    expect(find.text('رقم الطلب: incoming-request'), findsNothing);
    expect(find.byType(TextField), findsNothing);
    expect(find.byType(AlertDialog), findsNothing);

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
