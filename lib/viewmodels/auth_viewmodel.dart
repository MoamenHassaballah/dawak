import 'dart:convert';

import 'package:dawak/models/login_response.dart';
import 'package:dawak/models/verify_signup_otp_response.dart';
import 'package:dawak/network/api_endpoints.dart';
import 'package:dawak/network/base_api.dart';
import 'package:dawak/storage/auth_session_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

enum SignupFailure { connection, invalidResponse, unknown }

enum LoginFailure {
  connection,
  invalidResponse,
  invalidCredentials,
  emailNotVerified,
  rateLimited,
  storage,
  inactiveAccount,
  unknown,
}

enum PasswordRecoveryFailure { connection, invalidResponse, unknown }

class PasswordRecoveryResult {
  const PasswordRecoveryResult.success({this.message, this.accessToken})
    : isSuccess = true,
      failure = null;

  const PasswordRecoveryResult.failure(this.failure, {this.message})
    : isSuccess = false,
      accessToken = null;

  final bool isSuccess;
  final String? message;
  final String? accessToken;
  final PasswordRecoveryFailure? failure;
}

enum VerifySignupOtpFailure { connection, invalidResponse, unknown }

class VerifySignupOtpResult {
  const VerifySignupOtpResult.success({this.response, this.message})
    : isSuccess = true,
      failure = null;

  const VerifySignupOtpResult.failure(this.failure, {this.message})
    : isSuccess = false,
      response = null;

  final bool isSuccess;
  final VerifySignupOtpResponse? response;
  final String? message;
  final VerifySignupOtpFailure? failure;
}

class SignupResult {
  const SignupResult.success(this.message) : isSuccess = true, failure = null;

  const SignupResult.failure(this.failure, {this.message}) : isSuccess = false;

  final bool isSuccess;
  final String? message;
  final SignupFailure? failure;
}

class LoginResult {
  const LoginResult.success(this.response) : isSuccess = true, failure = null;

  const LoginResult.failure(this.failure, {this.response}) : isSuccess = false;

  final bool isSuccess;
  final LoginResponse? response;
  final LoginFailure? failure;
}

enum ResendOtpFailure { connection, invalidResponse, unknown }

class ResendOtpResult {
  const ResendOtpResult.success({this.message})
    : isSuccess = true,
      failure = null;
  const ResendOtpResult.failure(this.failure, {this.message})
    : isSuccess = false;

  final bool isSuccess;
  final String? message;
  final ResendOtpFailure? failure;
}

class AuthViewModel extends ChangeNotifier {
  AuthViewModel({BaseApi? api, AuthSessionStorage? sessionStorage})
    : _api = api ?? BaseApi(),
      _sessionStorage = sessionStorage ?? SecureAuthSessionStorage();

  final BaseApi _api;
  final AuthSessionStorage _sessionStorage;
  bool _isLoading = false;

  bool get isLoading => _isLoading;

  Future<SignupResult> signupPatient({
    required String email,
    required String phone,
    required String password,
    required String fullName,
  }) {
    return _signup(
      endpoint: ApiEndpoints.patientSignup,
      body: {
        'email': email.trim(),
        'phone': phone.trim(),
        'password': password,
        'fullName': fullName.trim(),
      },
    );
  }

  Future<SignupResult> signupPharmacy({
    required String email,
    required String phone,
    required String password,
    required String pharmacyName,
    required double latitude,
    required double longitude,
    required String address,
    required String legalDocs,
  }) {
    return _signup(
      endpoint: ApiEndpoints.pharmacySignup,
      body: {
        'email': email.trim(),
        'phone': phone.trim(),
        'password': password,
        'pharmacyName': pharmacyName.trim(),
        'latitude': latitude.toString(),
        'longitude': longitude.toString(),
        'address': address.trim(),
        'legal_docs': legalDocs,
      },
    );
  }

  Future<SignupResult> _signup({
    required String endpoint,
    required Map<String, String> body,
  }) async {
    if (_isLoading) {
      return const SignupResult.failure(SignupFailure.unknown);
    }

    _isLoading = true;
    notifyListeners();

    try {
      final response = await _api.post(endpoint, body: body);
      final decodedBody = jsonDecode(response.body);
      if (decodedBody is! Map<String, dynamic>) {
        return const SignupResult.failure(SignupFailure.invalidResponse);
      }

      final message = decodedBody['message'];
      final responseMessage = message is String && message.trim().isNotEmpty
          ? message
          : null;
      final isSuccess =
          response.statusCode >= 200 &&
          response.statusCode < 300 &&
          decodedBody['success'] == true;

      if (isSuccess) {
        return SignupResult.success(responseMessage ?? 'Signup successful.');
      }

      return SignupResult.failure(
        SignupFailure.unknown,
        message: responseMessage,
      );
    } on FormatException {
      return const SignupResult.failure(SignupFailure.invalidResponse);
    } on http.ClientException {
      return const SignupResult.failure(SignupFailure.connection);
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<VerifySignupOtpResult> verifySignupOtp({
    required String email,
    required String otp,
  }) async {
    if (_isLoading) {
      return const VerifySignupOtpResult.failure(
        VerifySignupOtpFailure.unknown,
      );
    }

    _isLoading = true;
    notifyListeners();

    try {
      final response = await _api.post(
        ApiEndpoints.verifySignupOtp,
        body: {'email': email.trim(), 'otp': otp.trim()},
      );

      final decodedBody = jsonDecode(response.body);
      final verifyResponse = VerifySignupOtpResponse.fromJson(decodedBody);

      final isSuccessful =
          response.statusCode >= 200 &&
          response.statusCode < 300 &&
          verifyResponse.success;

      if (!isSuccessful) {
        return VerifySignupOtpResult.failure(
          VerifySignupOtpFailure.unknown,
          message: verifyResponse.message,
        );
      }

      return VerifySignupOtpResult.success(
        response: verifyResponse,
        message: verifyResponse.message,
      );
    } on FormatException {
      return const VerifySignupOtpResult.failure(
        VerifySignupOtpFailure.invalidResponse,
      );
    } on http.ClientException {
      return const VerifySignupOtpResult.failure(
        VerifySignupOtpFailure.connection,
      );
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<LoginResult> login({
    required String email,
    required String password,
  }) async {
    if (_isLoading) {
      return const LoginResult.failure(LoginFailure.unknown);
    }

    _isLoading = true;
    notifyListeners();

    try {
      final response = await _api.post(
        ApiEndpoints.login,
        body: {'email': email.trim(), 'password': password},
      );

      debugPrint("login error: ${response.body.toString()}");
      final loginResponse = LoginResponse.fromJson(jsonDecode(response.body));
      final isSuccessfulResponse =
          response.statusCode >= 200 &&
          response.statusCode < 300 &&
          loginResponse.success;

      if (!isSuccessfulResponse) {
        final loginMessage = loginResponse.message?.toLowerCase() ?? '';
        if (loginMessage.contains('verify your email')) {
          return LoginResult.failure(
            LoginFailure.emailNotVerified,
            response: loginResponse,
          );
        }
        return LoginResult.failure(
          response.statusCode == 429
              ? LoginFailure.rateLimited
              : LoginFailure.invalidCredentials,
        );
      }

      final accountStatus = loginResponse.accountStatus?.trim().toLowerCase();
      if (accountStatus != null && accountStatus != 'active') {
        return LoginResult.failure(
          LoginFailure.inactiveAccount,
          response: loginResponse,
        );
      }

      final userId = loginResponse.userId;
      final userType = loginResponse.userType;
      final accessToken = loginResponse.accessToken;
      if (userId == null ||
          userId.isEmpty ||
          userType == null ||
          userType.isEmpty ||
          accessToken == null ||
          accessToken.isEmpty) {
        return const LoginResult.failure(LoginFailure.invalidResponse);
      }

      try {
        await _sessionStorage.saveSession(
          accessToken: accessToken,
          refreshToken: loginResponse.refreshToken,
          userId: userId,
          userType: userType,
          firstName: loginResponse.firstName,
          accountStatus: loginResponse.accountStatus,
        );
      } on PlatformException {
        return const LoginResult.failure(LoginFailure.storage);
      }

      return LoginResult.success(loginResponse);
    } on FormatException {
      return const LoginResult.failure(LoginFailure.invalidResponse);
    } on http.ClientException {
      return const LoginResult.failure(LoginFailure.connection);
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<ResendOtpResult> resendSignupOtp({required String email}) async {
    if (_isLoading) {
      return const ResendOtpResult.failure(ResendOtpFailure.unknown);
    }

    _isLoading = true;
    notifyListeners();
    try {
      final response = await _api.post(
        ApiEndpoints.resendSignupOtp,
        body: {'email': email.trim()},
      );
      final decodedBody = jsonDecode(response.body);
      if (decodedBody is! Map<String, dynamic>) {
        return const ResendOtpResult.failure(ResendOtpFailure.invalidResponse);
      }
      final message = decodedBody['message'];
      final responseMessage = message is String && message.trim().isNotEmpty
          ? message
          : null;
      if (response.statusCode >= 200 &&
          response.statusCode < 300 &&
          decodedBody['success'] == true) {
        return ResendOtpResult.success(message: responseMessage);
      }
      return ResendOtpResult.failure(
        ResendOtpFailure.unknown,
        message: responseMessage,
      );
    } on FormatException {
      return const ResendOtpResult.failure(ResendOtpFailure.invalidResponse);
    } on http.ClientException {
      return const ResendOtpResult.failure(ResendOtpFailure.connection);
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<PasswordRecoveryResult> requestPasswordReset({required String email}) {
    debugPrint("requestPasswordReset: $email");
    return _passwordRecoveryRequest(ApiEndpoints.forgetPassword, {
      'email': email.trim(),
    });
  }

  Future<PasswordRecoveryResult> verifyPasswordResetOtp({
    required String email,
    required String otp,
  }) {
    return _passwordRecoveryRequest(ApiEndpoints.verifyOtp, {
      'email': email.trim(),
      'otp': otp,
    }, requiresAccessToken: true);
  }

  Future<PasswordRecoveryResult> resetPassword({
    required String accessToken,
    required String newPassword,
    required String confirmPassword,
  }) {
    return _passwordRecoveryRequest(ApiEndpoints.resetPassword, {
      'access_token': accessToken,
      'new_password': newPassword,
      'confirm_password': confirmPassword,
    });
  }

  Future<PasswordRecoveryResult> _passwordRecoveryRequest(
    String endpoint,
    Map<String, String> body, {
    bool requiresAccessToken = false,
  }) async {
    if (_isLoading) {
      return const PasswordRecoveryResult.failure(
        PasswordRecoveryFailure.unknown,
      );
    }

    _isLoading = true;
    notifyListeners();

    try {
      final response = await _api.post(endpoint, body: body);
      debugPrint("_passwordRecoveryRequest: ${response.body.toString()}");
      final decodedBody = jsonDecode(response.body);
      if (decodedBody is! Map<String, dynamic>) {
        return const PasswordRecoveryResult.failure(
          PasswordRecoveryFailure.invalidResponse,
        );
      }

      final message = decodedBody['message'];
      final responseMessage = message is String && message.trim().isNotEmpty
          ? message
          : null;
      final isSuccessfulResponse =
          response.statusCode >= 200 &&
          response.statusCode < 300 &&
          decodedBody['success'] == true;
      if (!isSuccessfulResponse) {
        return PasswordRecoveryResult.failure(
          PasswordRecoveryFailure.unknown,
          message: responseMessage,
        );
      }

      String? accessToken;
      if (requiresAccessToken) {
        final session = decodedBody['session'];
        if (session is! Map<String, dynamic> ||
            session['access_token'] is! String ||
            (session['access_token'] as String).isEmpty) {
          return PasswordRecoveryResult.failure(
            PasswordRecoveryFailure.invalidResponse,
            message: responseMessage,
          );
        }
        accessToken = session['access_token'] as String;
      }

      return PasswordRecoveryResult.success(
        message: responseMessage,
        accessToken: accessToken,
      );
    } on FormatException {
      return const PasswordRecoveryResult.failure(
        PasswordRecoveryFailure.invalidResponse,
      );
    } on http.ClientException {
      return const PasswordRecoveryResult.failure(
        PasswordRecoveryFailure.connection,
      );
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _api.close();
    super.dispose();
  }
}
