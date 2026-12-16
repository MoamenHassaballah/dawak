class VerifySignupOtpResponse {
  const VerifySignupOtpResponse({
    required this.success,
    this.message,
    this.user,
    this.session,
  });

  factory VerifySignupOtpResponse.fromJson(Object? json) {
    if (json is! Map<String, dynamic>) {
      throw const FormatException(
        'Verify signup OTP response must be a JSON object.',
      );
    }

    final userJson = json['user'];
    final sessionJson = json['session'];

    return VerifySignupOtpResponse(
      success: json['success'] == true,
      message: json['message'] is String ? json['message'] as String : null,
      user: userJson is Map<String, dynamic>
          ? VerifySignupOtpUser.fromJson(userJson)
          : null,
      session: sessionJson is Map<String, dynamic>
          ? VerifySignupOtpSession.fromJson(sessionJson)
          : null,
    );
  }

  final bool success;
  final String? message;
  final VerifySignupOtpUser? user;
  final VerifySignupOtpSession? session;
}

class VerifySignupOtpUser {
  const VerifySignupOtpUser({
    required this.id,
    required this.email,
  });

  factory VerifySignupOtpUser.fromJson(Map<String, dynamic> json) {
    return VerifySignupOtpUser(
      id: json['id'] is String ? json['id'] as String : '',
      email: json['email'] is String ? json['email'] as String : '',
    );
  }

  final String id;
  final String email;
}

class VerifySignupOtpSession {
  const VerifySignupOtpSession({
    this.accessToken,
    this.refreshToken,
    this.tokenType,
  });

  factory VerifySignupOtpSession.fromJson(Map<String, dynamic> json) {
    return VerifySignupOtpSession(
      accessToken: json['access_token'] is String
          ? json['access_token'] as String
          : null,
      refreshToken: json['refresh_token'] is String
          ? json['refresh_token'] as String
          : null,
      tokenType: json['token_type'] is String
          ? json['token_type'] as String
          : null,
    );
  }

  final String? accessToken;
  final String? refreshToken;
  final String? tokenType;
}
