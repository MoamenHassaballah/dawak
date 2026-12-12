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

  testWidgets('removes a request when pharmacy marks it unavailable', (
    tester,
  ) async {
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
              body: PharmacyRequestsWidget(
                unrespondedOnly: true,
                initialRequests: const [
                  PharmacyRequest(
                    id: 'request-2',
                    medicineNameKey: 'concorName',
                    detailsKey: 'tabletPack',
                    receivedMinutesAgo: 2,
                    responseMinutesRemaining: 7,
                    availablePharmacies: 2,
                  ),
                  PharmacyRequest(
                    id: 'responded-request',
                    medicineNameKey: '',
                    detailsKey: '',
                    receivedMinutesAgo: 0,
                    responseMinutesRemaining: 0,
                    availablePharmacies: 0,
                    medicineName: 'Responded medicine',
                    hasResponded: true,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(
      find.byKey(const ValueKey('unavailable-request-request-2')),
    );
    await tester.pumpAndSettle();

    expect(find.text('كونكور 5 ملغ (Concor)'), findsNothing);
    expect(find.text('Responded medicine'), findsNothing);
    expect(find.text('Recent requests (0 new)'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
