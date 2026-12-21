import 'package:dawak/network/one_signal_service.dart';
import 'package:dawak/navigation/app_route_observer.dart';
import 'package:dawak/splash_screen.dart';
import 'package:dawak/views/views_constants/app_colors.dart';
import 'package:dawak/viewmodels/auth_viewmodel.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await EasyLocalization.ensureInitialized();

  await Supabase.initialize(
    url: 'https://mmdufssxglpvtoqiokpj.supabase.co',
    publishableKey: 'sb_publishable_yptyLvF1nElwUcLmZeEe2Q_5HfiVFPX',
  );

  final session = Supabase.instance.client.auth.currentSession;
  debugPrint("auth session: $session");
  if (session != null) {}

  await OneSignalService.initialize();

  runApp(
    EasyLocalization(
      supportedLocales: const [Locale('en'), Locale('ar')],
      path: 'assets/translations',
      fallbackLocale: const Locale('ar'),
      startLocale: const Locale('ar'),
      saveLocale: true,
      child: const MyApp(),
    ),
  );
}

final supabase = Supabase.instance.client;

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  // This widget is the root of your application.
  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => AuthViewModel(),
      child: MaterialApp(
        title: 'Flutter Demo',
        navigatorObservers: [appRouteObserver],
        theme: ThemeData(
          // This is the theme of your application.
          //
          // TRY THIS: Try running your application with "flutter run". You'll see
          // the application has a purple toolbar. Then, without quitting the app,
          // try changing the seedColor in the colorScheme below to Colors.green
          // and then invoke "hot reload" (save your changes or press the "hot
          // reload" button in a Flutter-supported IDE, or press "r" if you used
          // the command line to start the app).
          //
          // Notice that the counter didn't reset back to zero; the application
          // state is not lost during the reload. To reset the state, use hot
          // restart instead.
          //
          // This works for code too, not just values: Most code changes can be
          // tested with just a hot reload.
          colorScheme: .fromSeed(
            seedColor: Color(int.parse('0xFF00475D')),
            secondary: Color(int.parse('0xFF4DB692')),
          ).copyWith(surface: AppColors.background),
        ),
        themeMode: .light,
        localizationsDelegates: context.localizationDelegates,
        supportedLocales: context.supportedLocales,
        locale: context.locale,
        home: const SplashScreen(),
      ),
    );
  }
}
