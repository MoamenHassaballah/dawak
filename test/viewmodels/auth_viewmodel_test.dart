import 'dart:convert';

import 'package:dawak/network/base_api.dart';
import 'package:dawak/storage/auth_session_storage.dart';
import 'package:dawak/viewmodels/auth_viewmodel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test(
    'patient signup sends expected fields and returns success message',
    () async {
      final client = MockClient((request) async {
        expect(request.url.path, '/auth/patient/signup');
        expect(request.method, 'POST');
        expect(jsonDecode(request.body), {
          'email': 'patient@example.com',
          'phone': '123456789',
          'password': 'password123',
          'fullName': 'Test Patient',
        });
        return http.Response(
          jsonEncode({'success': true, 'message': 'Signup successful.'}),
          201,
        );
      });
      final viewModel = AuthViewModel(api: BaseApi(client: client));
      addTearDown(viewModel.dispose);

      final result = await viewModel.signupPatient(
        email: ' patient@example.com ',
        phone: '123456789',
        password: 'password123',
        fullName: 'Test Patient',
      );

      expect(result.isSuccess, isTrue);
      expect(result.message, 'Signup successful.');
      expect(viewModel.isLoading, isFalse);
    },
  );

  test('patient signup exposes the server error message', () async {
    final client = MockClient((_) async {
      return http.Response(
        jsonEncode({
          'success': false,
          'message': 'For security purposes, wait before trying again.',
        }),
        429,
      );
    });
    final viewModel = AuthViewModel(api: BaseApi(client: client));
    addTearDown(viewModel.dispose);

    final result = await viewModel.signupPatient(
      email: 'patient@example.com',
      phone: '123456789',
      password: 'password123',
      fullName: 'Test Patient',
    );

    expect(result.isSuccess, isFalse);
    expect(result.message, 'For security purposes, wait before trying again.');
  });

  test(
    'pharmacy signup sends address coordinates and returns the server message',
    () async {
      final client = MockClient((request) async {
        expect(request.url.path, '/auth/pharmacy/signup');
        expect(request.method, 'POST');
        expect(jsonDecode(request.body), {
          'email': 'pharmacy@example.com',
          'phone': '0123456789',
          'password': 'password123',
          'pharmacyName': 'Test Pharmacy',
          'latitude': '12.22',
          'longitude': '30.4343',
          'address': 'Pharmacy address',
          'legal_docs': 'https://example.com/pharmacy-documents/license.pdf',
        });
        return http.Response(
          jsonEncode({'success': true, 'message': 'Signup successful.'}),
          201,
        );
      });
      final viewModel = AuthViewModel(api: BaseApi(client: client));
      addTearDown(viewModel.dispose);

      final result = await viewModel.signupPharmacy(
        email: ' pharmacy@example.com ',
        phone: '0123456789',
        password: 'password123',
        pharmacyName: 'Test Pharmacy',
        latitude: 12.22,
        longitude: 30.4343,
        address: 'Pharmacy address',
        legalDocs: 'https://example.com/pharmacy-documents/license.pdf',
      );

      expect(result.isSuccess, isTrue);
      expect(result.message, 'Signup successful.');
      expect(viewModel.isLoading, isFalse);
    },
  );

  test(
    'login saves the required session data and returns the minimal model',
    () async {
      final sessionStorage = _MemoryAuthSessionStorage();
      final client = MockClient((request) async {
        expect(request.url.path, '/auth/login');
        expect(request.method, 'POST');
        expect(jsonDecode(request.body), {
          'email': 'patient@example.com',
          'password': 'password123',
        });
        return http.Response(
          jsonEncode({
            'success': true,
            'message': 'Login successful.',
            'user': {
              'id': 'patient-id',
              'email': 'patient@example.com',
              'user_metadata': {
                'account_type': 'patient',
                'full_name': 'Test Patient',
                'account_status': 'active',
              },
            },
            'session': {
              'access_token': 'access-token',
              'refresh_token': 'refresh-token',
              'user': {'id': 'duplicate-user-id'},
            },
          }),
          200,
        );
      });
      final viewModel = AuthViewModel(
        api: BaseApi(client: client),
        sessionStorage: sessionStorage,
      );
      addTearDown(viewModel.dispose);

      final result = await viewModel.login(
        email: ' patient@example.com ',
        password: 'password123',
      );

      expect(result.isSuccess, isTrue);
      expect(result.response?.userId, 'patient-id');
      expect(result.response?.accessToken, 'access-token');
      expect(sessionStorage.accessToken, 'access-token');
      expect(sessionStorage.refreshToken, 'refresh-token');
      expect(sessionStorage.userId, 'patient-id');
      expect(sessionStorage.userType, 'patient');
      expect(sessionStorage.firstName, 'Test');
      expect(result.response?.accountStatus, 'active');
      expect(sessionStorage.accountStatus, 'active');
    },
  );

  test('pharmacy login persists pharmacy session data', () async {
    final sessionStorage = _MemoryAuthSessionStorage();
    final client = MockClient((_) async {
      return http.Response(
        jsonEncode({
          'success': true,
          'user': {
            'id': 'pharmacy-id',
            'user_metadata': {
              'account_type': 'pharmacy',
              'full_name': 'Test Pharmacy',
            },
          },
          'session': {
            'access_token': 'pharmacy-access-token',
            'refresh_token': 'pharmacy-refresh-token',
          },
        }),
        200,
      );
    });
    final viewModel = AuthViewModel(
      api: BaseApi(client: client),
      sessionStorage: sessionStorage,
    );
    addTearDown(viewModel.dispose);

    final result = await viewModel.login(
      email: 'pharmacy@example.com',
      password: 'password123',
    );

    expect(result.isSuccess, isTrue);
    expect(sessionStorage.userId, 'pharmacy-id');
    expect(sessionStorage.userType, 'pharmacy');
    expect(sessionStorage.accessToken, 'pharmacy-access-token');
    expect(sessionStorage.refreshToken, 'pharmacy-refresh-token');
    expect(sessionStorage.firstName, 'Test');
  });

  test('login treats an echoed request body as invalid credentials', () async {
    final client = MockClient((_) async {
      return http.Response(
        jsonEncode({'email': 'patient@example.com', 'password': 'password123'}),
        401,
      );
    });
    final viewModel = AuthViewModel(
      api: BaseApi(client: client),
      sessionStorage: _MemoryAuthSessionStorage(),
    );
    addTearDown(viewModel.dispose);

    final result = await viewModel.login(
      email: 'patient@example.com',
      password: 'password123',
    );

    expect(result.isSuccess, isFalse);
    expect(result.failure, LoginFailure.invalidCredentials);
  });

  test('login requires account type before saving the session', () async {
    final sessionStorage = _MemoryAuthSessionStorage();
    final client = MockClient((_) async {
      return http.Response(
        jsonEncode({
          'success': true,
          'user': {'id': 'patient-id'},
          'session': {'access_token': 'access-token'},
        }),
        200,
      );
    });
    final viewModel = AuthViewModel(
      api: BaseApi(client: client),
      sessionStorage: sessionStorage,
    );
    addTearDown(viewModel.dispose);

    final result = await viewModel.login(
      email: 'patient@example.com',
      password: 'password123',
    );

    expect(result.isSuccess, isFalse);
    expect(result.failure, LoginFailure.invalidResponse);
    expect(sessionStorage.userId, isNull);
    expect(sessionStorage.userType, isNull);
  });

  test(
    'password recovery sends email and verifies OTP to return access token',
    () async {
      final requests = <http.Request>[];
      final client = MockClient((request) async {
        requests.add(request);
        return http.Response(
          jsonEncode({
            'success': true,
            'message': 'Verified.',
            'session': {'access_token': 'recovery-access-token'},
          }),
          200,
        );
      });
      final viewModel = AuthViewModel(api: BaseApi(client: client));
      addTearDown(viewModel.dispose);

      final requestResult = await viewModel.requestPasswordReset(
        email: ' patient@example.com ',
      );
      final verifyResult = await viewModel.verifyPasswordResetOtp(
        email: ' patient@example.com ',
        otp: '123456',
      );

      expect(requests[0].url.path, '/auth/forget-password');
      expect(jsonDecode(requests[0].body), {'email': 'patient@example.com'});
      expect(requestResult.isSuccess, isTrue);
      expect(requests[1].url.path, '/auth/verify-otp');
      expect(jsonDecode(requests[1].body), {
        'email': 'patient@example.com',
        'otp': '123456',
      });
      expect(verifyResult.isSuccess, isTrue);
      expect(verifyResult.accessToken, 'recovery-access-token');
    },
  );

  test('reset password sends verified access token and new password', () async {
    final client = MockClient((request) async {
      expect(request.url.path, '/auth/reset-password');
      expect(request.method, 'POST');
      expect(jsonDecode(request.body), {
        'access_token': 'recovery-access-token',
        'new_password': 'NewPassword123!',
        'confirm_password': 'NewPassword123!',
      });
      return http.Response(
        jsonEncode({'success': true, 'message': 'Password changed.'}),
        200,
      );
    });
    final viewModel = AuthViewModel(api: BaseApi(client: client));
    addTearDown(viewModel.dispose);

    final result = await viewModel.resetPassword(
      accessToken: 'recovery-access-token',
      newPassword: 'NewPassword123!',
      confirmPassword: 'NewPassword123!',
    );

    expect(result.isSuccess, isTrue);
    expect(result.message, 'Password changed.');
  });

  test(
    'OTP verification rejects a successful response without access token',
    () async {
      final client = MockClient((_) async {
        return http.Response(
          jsonEncode({'success': true, 'message': 'Verified.'}),
          200,
        );
      });
      final viewModel = AuthViewModel(api: BaseApi(client: client));
      addTearDown(viewModel.dispose);

      final result = await viewModel.verifyPasswordResetOtp(
        email: 'patient@example.com',
        otp: '123456',
      );

      expect(result.isSuccess, isFalse);
      expect(result.failure, PasswordRecoveryFailure.invalidResponse);
    },
  );

  test(
    'verifySignupOtp sends email and otp to /auth/verify-signup-otp and returns response model',
    () async {
      final client = MockClient((request) async {
        expect(request.url.path, '/auth/verify-signup-otp');
        expect(request.method, 'POST');
        expect(jsonDecode(request.body), {
          'email': 'patient@example.com',
          'otp': '123456',
        });
        return http.Response(
          jsonEncode({
            'success': true,
            'message': 'تم تأكيد البريد الإلكتروني وتفعيل الحساب بنجاح.',
            'user': {
              'id': 'user-uuid',
              'email': 'patient@example.com',
            },
            'session': {
              'access_token': 'ACCESS_TOKEN',
              'refresh_token': 'REFRESH_TOKEN',
              'token_type': 'bearer',
            },
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });
      final viewModel = AuthViewModel(api: BaseApi(client: client));
      addTearDown(viewModel.dispose);

      final result = await viewModel.verifySignupOtp(
        email: ' patient@example.com ',
        otp: '123456',
      );

      expect(result.isSuccess, isTrue);
      expect(result.message, 'تم تأكيد البريد الإلكتروني وتفعيل الحساب بنجاح.');
      expect(result.response?.user?.id, 'user-uuid');
      expect(result.response?.user?.email, 'patient@example.com');
      expect(result.response?.session?.accessToken, 'ACCESS_TOKEN');
      expect(result.response?.session?.refreshToken, 'REFRESH_TOKEN');
      expect(result.response?.session?.tokenType, 'bearer');
    },
  );

  test('verifySignupOtp handles failure response correctly', () async {
    final client = MockClient((_) async {
      return http.Response(
        jsonEncode({
          'success': false,
          'message': 'رمز التحقق غير صحيح.',
        }),
        400,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    });
    final viewModel = AuthViewModel(api: BaseApi(client: client));
    addTearDown(viewModel.dispose);

    final result = await viewModel.verifySignupOtp(
      email: 'patient@example.com',
      otp: '000000',
    );

    expect(result.isSuccess, isFalse);
    expect(result.message, 'رمز التحقق غير صحيح.');
  });
}

class _MemoryAuthSessionStorage implements AuthSessionStorage {
  String? accessToken;
  String? refreshToken;
  String? userId;
  String? userType;
  String? firstName;
  String? accountStatus;

  @override
  Future<String?> readAccessToken() async => accessToken;

  @override
  Future<String?> readRefreshToken() async => refreshToken;

  @override
  Future<String?> readUserId() async => userId;

  @override
  Future<String?> readUserType() async => userType;

  @override
  Future<String?> readFirstName() async => firstName;

  @override
  Future<String?> readAccountStatus() async => accountStatus;

  @override
  Future<void> clearSession() async {
    accessToken = null;
    refreshToken = null;
    userId = null;
    userType = null;
    firstName = null;
    accountStatus = null;
  }

  @override
  Future<void> saveSession({
    required String accessToken,
    required String? refreshToken,
    required String userId,
    required String userType,
    required String? firstName,
    required String? accountStatus,
  }) async {
    this.accessToken = accessToken;
    this.refreshToken = refreshToken;
    this.userId = userId;
    this.userType = userType;
    this.firstName = firstName;
    this.accountStatus = accountStatus;
  }
}
