import 'package:dawak/views/pharmacy/pharmacy_account_update_sheets.dart';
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

  testWidgets('email and password forms validate and show pending API notice', (
    tester,
  ) async {
    await tester.pumpWidget(_securitySheetApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open email sheet'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextFormField), '');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Please enter your email address'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField), 'new@example.com');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Email and password changes will be available when the pharmacy account APIs are connected. No changes were saved.',
      ),
      findsOneWidget,
    );

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open password sheet'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Please enter your current password.'), findsOneWidget);
    expect(find.text('Please enter a new password.'), findsOneWidget);

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'oldPassword123');
    await tester.enterText(fields.at(1), 'newPassword123');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Email and password changes will be available when the pharmacy account APIs are connected. No changes were saved.',
      ),
      findsOneWidget,
    );
  });
}

Widget _securitySheetApp() {
  return EasyLocalization(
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
          body: Builder(
            builder: (context) => Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ElevatedButton(
                    onPressed: () => showPharmacyEmailUpdateSheet(
                      context,
                      initialEmail: 'current@example.com',
                    ),
                    child: const Text('Open email sheet'),
                  ),
                  ElevatedButton(
                    onPressed: () => showPharmacyPasswordUpdateSheet(context),
                    child: const Text('Open password sheet'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
