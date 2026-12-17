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

  testWidgets('submits a response for an active pharmacy request', (
    tester,
  ) async {
    PharmacyRequestResponse? response;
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
              body: SingleChildScrollView(
                child: PharmacyRequestsWidget(
                  initialRequests: const [
                    PharmacyRequest(
                      id: 'request-1',
                      medicineNameKey: 'concorName',
                      detailsKey: 'tabletPack',
                      receivedMinutesAgo: 2,
                      responseMinutesRemaining: 7,
                      availablePharmacies: 2,
                      isNew: true,
                    ),
                  ],
                  onSubmitResponse: (value) async {
                    response = value;
                    return true;
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('expand-request-request-1')));
    await tester.pumpAndSettle();

    final textFields = find.byType(TextField);
    expect(textFields, findsNWidgets(2));
    await tester.enterText(textFields.at(0), 'Medicine is available. Ready for pickup.');
    await tester.enterText(textFields.at(1), '150');
    await tester.pumpAndSettle();

    final submitButton = find.byKey(
      const ValueKey('submit-response-request-1'),
    );
    expect(submitButton, findsOneWidget);
    await tester.ensureVisible(submitButton);
    await tester.tap(submitButton);

    expect(response?.request.id, 'request-1');
    expect(response?.quantity, 1);
    expect(response?.price, 150);
    expect(response?.fullPack, isTrue);
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('expand-request-request-1')),
      findsNothing,
    );
    expect(tester.takeException(), isNull);
  });

}
