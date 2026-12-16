import 'dart:async';

import 'package:dawak/extensions/context_ext.dart';
import 'package:dawak/network/api_endpoints.dart';
import 'package:dawak/network/base_api.dart';
import 'package:dawak/network/one_signal_service.dart';
import 'package:dawak/storage/auth_session_storage.dart';
import 'package:dawak/storage/onboarding_storage.dart';
import 'package:dawak/views/authentication/login_screen.dart';
import 'package:dawak/views/onboarding/onboarding_parent.dart';
import 'package:dawak/views/pharmacy/pharmacy_home_page.dart';
import 'package:dawak/views/patient/patient_home_page.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key, this.sessionStorage, this.api});

  final AuthSessionStorage? sessionStorage;
  final BaseApi? api;

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  bool _isValidatingToken = false;

  @override
  void initState() {
    super.initState();
    _navigateFromSplash();
  }

  Future<void> _navigateFromSplash() async {
    await Future.delayed(const Duration(seconds: 2));
    if (!mounted) {
      return;
    }

    final sessionStorage = widget.sessionStorage ?? SecureAuthSessionStorage();
    final userId = await sessionStorage.readUserId();
    final accessToken = await sessionStorage.readAccessToken();
    final userType = await sessionStorage.readUserType();
    if (!mounted) {
      return;
    }

    final hasSessionData = [
      userId,
      accessToken,
      userType,
    ].any((value) => value?.trim().isNotEmpty == true);
    final hasCompleteSession =
        userId?.trim().isNotEmpty == true &&
        accessToken?.trim().isNotEmpty == true &&
        userType?.trim().isNotEmpty == true;

    if (hasSessionData && !hasCompleteSession) {
      await sessionStorage.clearSession();
      await OneSignalService.logout();
      if (mounted) {
        context.pushReplacement(const LoginScreen());
      }
      return;
    }

    if (hasCompleteSession) {
      if (userType != 'patient' && userType != 'pharmacy') {
        await sessionStorage.clearSession();
        await OneSignalService.logout();
        if (mounted) {
          context.pushReplacement(const LoginScreen());
        }
        return;
      }

      setState(() => _isValidatingToken = true);
      final isTokenValid = await _isAccessTokenValid(
        userId: userId!,
        accessToken: accessToken!,
        userType: userType!,
      );
      if (!mounted) {
        return;
      }
      setState(() => _isValidatingToken = false);
      if (isTokenValid == false) {
        await sessionStorage.clearSession();
        await OneSignalService.logout();
        if (mounted) {
          context.pushReplacement(const LoginScreen());
        }
        return;
      }

      final homePage = switch (userType) {
        'patient' => const PatientHomePage(),
        'pharmacy' => const PharmacyHomePage(),
        _ => const LoginScreen(),
      };
      context.pushReplacement(homePage);
      return;
    }

    final hasSeenOnboarding = await OnboardingStorage.hasSeenOnboarding();

    await OneSignalService.requestPermission();

    if (!mounted) {
      return;
    }
    context.pushReplacement(
      hasSeenOnboarding ? const LoginScreen() : const OnboardingParent(),
    );
  }

  Future<bool?> _isAccessTokenValid({
    required String userId,
    required String accessToken,
    required String userType,
  }) async {
    final api = widget.api ?? BaseApi();
    try {
      final response = await api
          .get(
            userType == 'patient'
                ? ApiEndpoints.patientProfile
                : ApiEndpoints.pharmacyProfile,
            body: userType == 'patient' ? {'id': userId} : null,
            headers: {'Authorization': 'Bearer $accessToken'},
          )
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 401) {
        return false;
      }
      if (response.statusCode >= 200 && response.statusCode < 300) {
        return true;
      }
      debugPrint(
        'Could not validate access token: HTTP ${response.statusCode}.',
      );
      return null;
    } on http.ClientException catch (error) {
      debugPrint('Could not validate access token: $error');
      return null;
    } on TimeoutException catch (error) {
      debugPrint('Access token validation timed out: $error');
      return null;
    } finally {
      if (widget.api == null) {
        api.close();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          Center(
            child: Image.asset('assets/icon/logo.png', width: 200, height: 200),
          ),
          if (_isValidatingToken)
            const Positioned(
              bottom: 24,
              left: 0,
              right: 0,
              child: Center(
                child: SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
