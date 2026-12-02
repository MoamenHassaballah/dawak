import 'package:dawak/models/pharmacy_profile.dart';
import 'package:dawak/views/pharmacy/pharmacy_account_update_sheets.dart';
import 'package:dawak/viewmodels/pharmacy_viewmodel.dart';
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

  testWidgets('email and password forms validate and submit', (tester) async {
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
    expect(find.byType(TextFormField), findsNothing);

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
    expect(find.byType(TextFormField), findsNothing);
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
                      onUpdate: (email) async => PharmacyProfileResult.success(
                        _testProfile.copyWith(email: email),
                      ),
                      onSessionExpired: () async {},
                    ),
                    child: const Text('Open email sheet'),
                  ),
                  ElevatedButton(
                    onPressed: () => showPharmacyPasswordUpdateSheet(
                      context,
                      onUpdate: (_, _) async =>
                          const PharmacyPasswordResult.success(),
                      onSessionExpired: () async {},
                    ),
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

const _testProfile = PharmacyProfile(
  id: 'pharmacy-id',
  name: 'Test pharmacy',
  email: 'current@example.com',
  phone: '0123456789',
  address: 'Assiut, Egypt',
  status: 'active',
);
