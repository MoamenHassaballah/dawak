import 'dart:async';

import 'package:dawak/views/patient/patient_request_details_page.dart';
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

  testWidgets('filters unavailable responses and hides unavailable details', (
    tester,
  ) async {
    final responseEvents = StreamController<Map<String, dynamic>>.broadcast();
    addTearDown(responseEvents.close);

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
            home: PatientRequestDetailsPage(
              request: const {
                'id': 1,
                'name': 'Test request',
                'status': 'pending',
              },
              responses: const [
                {
                  'id': 10,
                  'request_id': 1,
                  'status': true,
                  'amount': 2,
                  'price': 50,
                  'notes': 'Available notes',
                  'pharmacy': {'name': 'Available pharmacy'},
                },
                {
                  'id': 11,
                  'request_id': 1,
                  'status': false,
                  'amount': 0,
                  'price': 0,
                  'alternative_medicine': 'Alternative',
                  'notes': 'Unavailable notes',
                  'pharmacy': {'name': 'Unavailable pharmacy'},
                },
              ],
              responseStream: responseEvents.stream,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Unavailable (1)'));
    await tester.pumpAndSettle();

    expect(find.text('Unavailable notes'), findsNothing);
    expect(find.textContaining('Unavailable notes'), findsOneWidget);
    expect(find.text('Available notes'), findsNothing);
    expect(find.text('Amount'), findsNothing);
    expect(find.text('Price'), findsNothing);
    expect(find.text('Alternative medicine'), findsNothing);
  });
}
