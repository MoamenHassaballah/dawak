import 'package:dawak/extensions/context_ext.dart';
import 'package:dawak/models/login_response.dart';
import 'package:dawak/models/verify_signup_otp_response.dart';
import 'package:dawak/viewmodels/auth_viewmodel.dart';
import 'package:dawak/views/authentication/password_recovery_flow.dart';
import 'package:dawak/views/authentication/reset_password_screen.dart';
import 'package:dawak/views/authentication/signup_account_selection.dart';
import 'package:dawak/views/guest/guest_main_page.dart';
import 'package:dawak/views/pharmacy/pharmacy_home_page.dart';
import 'package:dawak/views/patient/patient_home_page.dart';
import 'package:dawak/views/views_constants/app_colors.dart';
import 'package:dawak/views/views_constants/app_text_constants.dart';
import 'package:dawak/views/widgets/app_text.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final emailController = TextEditingController();
  final passwordController = TextEditingController();
  bool _isSecured = true;

  Future<void> _openForgotPassword() async {
    final email = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const ForgotPasswordSheet(),
    );
    if (!mounted || email == null) {
      return;
    }

    context.push(
      OtpVerificationScreen<String>(
        email: email,
        onVerify: (otp) async {
          final result = await context
              .read<AuthViewModel>()
              .verifyPasswordResetOtp(email: email, otp: otp);
          if (result.isSuccess && result.accessToken != null) {
            return OtpVerificationResult.success(result.accessToken!);
          }
          return OtpVerificationResult.failure(
            _recoveryErrorMessage(result, 'passwordRecoveryFailed'),
          );
        },
        onResend: (email) =>
            context.read<AuthViewModel>().resendSignupOtp(email: email),
        onSuccess: (_, accessToken) => ResetPasswordScreen(
          accessToken: accessToken,
          onPasswordReset: () {
            context.pushAndRemoveUntil(const LoginScreen(), (_) => false);
          },
        ),
      ),
    );
  }

  String _recoveryErrorMessage(
    PasswordRecoveryResult result,
    String fallbackKey,
  ) {
    if (result.message != null) {
      return result.message!;
    }
    return context.tr(switch (result.failure) {
      PasswordRecoveryFailure.connection => 'passwordRecoveryConnectionError',
      PasswordRecoveryFailure.invalidResponse =>
        'passwordRecoveryInvalidResponse',
      _ => fallbackKey,
    });
  }

  Future<void> _handleInactiveAccount(LoginResponse? response) async {
    final isPharmacy = response?.userType?.toLowerCase() == 'pharmacy';
    final needsEmailVerification = response == null || !response.emailVerified;
    final shouldVerify = !isPharmacy || needsEmailVerification;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: AppText(
          text: 'accountNotActiveTitle',
          style: AppTextConstants.subheadingStyle(dialogContext),
        ),
        content: AppText(
          text: shouldVerify
              ? 'accountEmailVerificationRequired'
              : 'pharmacyAwaitingAdminConfirmation',
          style: AppTextConstants.bodyStyle(dialogContext),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: AppText(text: 'cancel'),
          ),
          if (shouldVerify)
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: AppText(text: 'verifyEmail'),
            ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;

    final email = emailController.text.trim();
    final resendResult = await context.read<AuthViewModel>().resendSignupOtp(
      email: email,
    );
    if (!mounted) return;
    if (!resendResult.isSuccess) {
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: AppText(
            text: 'accountVerificationFailed',
            style: AppTextConstants.subheadingStyle(dialogContext),
          ),
          content: AppText(
            text:
                resendResult.message ??
                context.tr(switch (resendResult.failure) {
                  ResendOtpFailure.connection =>
                    'passwordRecoveryConnectionError',
                  ResendOtpFailure.invalidResponse =>
                    'passwordRecoveryInvalidResponse',
                  _ => 'resendOtpFailed',
                }),
            translate: resendResult.message == null,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: AppText(text: 'ok'),
            ),
          ],
        ),
      );
      return;
    }

    context.push(
      OtpVerificationScreen<VerifySignupOtpResponse>(
        email: email,
        onVerify: (otp) async {
          final fallbackMessage = context.tr('signupVerificationFailed');
          final verifyResult = await context
              .read<AuthViewModel>()
              .verifySignupOtp(email: email, otp: otp);
          if (verifyResult.isSuccess && verifyResult.response != null) {
            return OtpVerificationResult.success(verifyResult.response!);
          }
          return OtpVerificationResult.failure(
            verifyResult.message ?? fallbackMessage,
          );
        },
        onResend: (email) =>
            context.read<AuthViewModel>().resendSignupOtp(email: email),
        onSuccessCallback: (screenContext, response) async {
          await showDialog<void>(
            context: screenContext,
            barrierDismissible: false,
            builder: (dialogContext) => AlertDialog(
              title: AppText(text: 'signupVerificationSuccessTitle'),
              content: AppText(
                text:
                    response.message ??
                    context.tr('signupVerificationSuccessMessage'),
                translate: response.message == null,
              ),
              actions: [
                TextButton(
                  onPressed: () {
                    Navigator.of(dialogContext).pop();
                    screenContext.pushAndRemoveUntil(
                      const LoginScreen(),
                      (_) => false,
                    );
                  },
                  child: AppText(text: 'ok'),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _submitLogin() async {
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    final result = await context.read<AuthViewModel>().login(
      email: emailController.text,
      password: passwordController.text,
    );

    if (!mounted) {
      return;
    }

    if (result.isSuccess) {
      final homePage = switch (result.response?.userType) {
        'patient' => const PatientHomePage(),
        'pharmacy' => const PharmacyHomePage(),
        _ => null,
      };
      if (homePage != null) {
        context.pushAndRemoveUntil(homePage, (route) => false);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.tr('pharmacyHomeComingSoon'))),
        );
      }
      return;
    }

    if (result.failure == LoginFailure.inactiveAccount ||
        result.failure == LoginFailure.emailNotVerified) {
      await _handleInactiveAccount(result.response);
      return;
    }

    final messageKey = switch (result.failure) {
      LoginFailure.connection => 'loginConnectionError',
      LoginFailure.invalidResponse => 'loginInvalidResponse',
      LoginFailure.invalidCredentials => 'loginInvalidCredentials',
      LoginFailure.rateLimited => 'loginRateLimited',
      LoginFailure.storage => 'loginStorageError',
      _ => 'loginFailed',
    };

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(context.tr('loginErrorTitle')),
        content: Text(context.tr(messageKey)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(context.tr('ok')),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    emailController.dispose();
    passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isLoading = context.watch<AuthViewModel>().isLoading;

    return Scaffold(
      body: Container(
        decoration: BoxDecoration(color: AppColors.background),
        padding: EdgeInsets.all(16),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,

                children: [
                  Image.asset(
                    'assets/icon/logo_shadow.png',
                    width: 100,
                    height: 100,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    "Dawak",
                    style: AppTextConstants.headingStyle(context).copyWith(
                      fontSize: 40,
                      fontFamily: 'Poppins',
                      color: AppColors.primary,
                    ),
                    textAlign: .center,
                  ),
                  Text(
                    "دواك",
                    style: AppTextConstants.headingStyle(context).copyWith(
                      fontSize: 40,
                      fontFamily: 'Tajawal',
                      color: AppColors.primary,
                    ),
                    textAlign: .center,
                  ),

                  const SizedBox(height: 40),

                  AppText(
                    text: "welcomeBack",
                    style: AppTextConstants.subheadingStyle(context),
                  ),
                  AppText(text: "loginToContinue", color: AppColors.grey),

                  const SizedBox(height: 24),

                  Form(
                    key: _formKey,
                    child: Column(
                      children: [
                        TextFormField(
                          controller: emailController,
                          decoration: InputDecoration(
                            label: AppText(
                              text: "email",
                              color: AppColors.grey,
                            ),
                            fillColor: Colors.white,
                            focusColor: Colors.white,
                            filled: true,
                            prefixIcon: Icon(
                              Icons.email_outlined,
                              color: AppColors.primary,
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderSide: BorderSide(
                                width: 1,
                                color: AppColors.stroke,
                              ),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderSide: BorderSide(
                                width: 1,
                                color: AppColors.primary,
                              ),
                              borderRadius: BorderRadius.circular(10),
                            ),

                            errorBorder: OutlineInputBorder(
                              borderSide: BorderSide(
                                width: 1,
                                color: Colors.redAccent,
                              ),
                            ),
                          ),
                          keyboardType: TextInputType.emailAddress,
                          validator: (value) {
                            final email = value?.trim() ?? '';
                            if (email.isEmpty) {
                              return context.tr('emailRequired');
                            }
                            if (!RegExp(
                              r"^[\w-.]+@([\w-]+\.)+[\w-]{2,}$",
                            ).hasMatch(email)) {
                              return context.tr('emailInvalid');
                            }
                            return null;
                          },
                          onTapOutside: (_) => FocusScope.of(context).unfocus(),
                        ),

                        const SizedBox(height: 16),
                        TextFormField(
                          controller: passwordController,
                          obscureText: _isSecured,
                          decoration: InputDecoration(
                            fillColor: Colors.white,
                            focusColor: Colors.white,
                            filled: true,
                            label: AppText(
                              text: "password",
                              color: AppColors.grey,
                            ),
                            prefixIcon: Icon(
                              Icons.lock_outline,
                              color: AppColors.primary,
                            ),
                            suffixIcon: IconButton(
                              onPressed: () {
                                setState(() {
                                  _isSecured = !_isSecured;
                                });
                              },
                              icon: Icon(
                                _isSecured
                                    ? Icons.visibility_outlined
                                    : Icons.visibility_off_outlined,
                              ),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderSide: BorderSide(
                                width: 1,
                                color: AppColors.stroke,
                              ),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderSide: BorderSide(
                                width: 1,
                                color: AppColors.primary,
                              ),
                              borderRadius: BorderRadius.circular(10),
                            ),

                            errorBorder: OutlineInputBorder(
                              borderSide: BorderSide(
                                width: 1,
                                color: Colors.redAccent,
                              ),
                            ),
                          ),
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return context.tr('passwordRequired');
                            }
                            if (value.length < 8) {
                              return context.tr('passwordTooShort');
                            }
                            return null;
                          },
                          onTapOutside: (_) => FocusScope.of(context).unfocus(),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 8),

                  TextButton(
                    onPressed: _openForgotPassword,
                    style: TextButton.styleFrom(alignment: .centerEnd),
                    child: AppText(text: "forgotPassword"),
                  ),
                  const SizedBox(height: 32),
                  ElevatedButton(
                    onPressed: isLoading ? null : _submitLogin,
                    style: ElevatedButton.styleFrom(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadiusGeometry.circular(20),
                      ),
                      backgroundColor: AppColors.primary,
                      fixedSize: Size.fromHeight(50),
                    ),

                    child: isLoading
                        ? const SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(
                              color: Colors.white,
                            ),
                          )
                        : AppText(
                            text: "login",
                            color: Colors.white,
                            style: AppTextConstants.subheadingStyle(
                              context,
                            ).copyWith(fontSize: 25),
                          ),
                  ),

                  const SizedBox(height: 24),

                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    spacing: 10,
                    children: [
                      AppText(text: "dontHaveAccount"),
                      InkWell(
                        onTap: () {
                          context.push(SignupAccountSelection());
                        },
                        child: AppText(
                          text: "createNewAccount",
                          style: AppTextConstants.bodyStyle(
                            context,
                          ).copyWith(fontWeight: .w600),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 10),

                  InkWell(
                    onTap: () {
                      context.pushReplacement(GuestMainPage());
                    },
                    child: AppText(
                      text: "continueAsGuest",
                      style: AppTextConstants.bodyStyle(context).copyWith(
                        fontWeight: .w600,
                        decoration: TextDecoration.underline,
                        decorationThickness: 10,
                        decorationColor: AppColors.accent2,
                      ),
                      color: AppColors.accent2,
                      textAlign: .center,
                    ),
                  ),

                  const SizedBox(height: 20),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
