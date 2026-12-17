class LoginResponse {
  const LoginResponse({
    required this.success,
    this.message,
    this.userId,
    this.userType,
    this.accountStatus,
    this.emailVerified = false,
    this.firstName,
    this.accessToken,
    this.refreshToken,
  });

  factory LoginResponse.fromJson(Object? json) {
    if (json is! Map<String, dynamic>) {
      throw const FormatException('Login response must be a JSON object.');
    }

    final user = json['user'];
    final session = json['session'];
    final userMetadata = user is Map<String, dynamic>
        ? user['user_metadata']
        : null;

    return LoginResponse(
      success: json['success'] == true,
      message: _stringValue(json['message']),
      userId: user is Map<String, dynamic> ? _stringValue(user['id']) : null,
      userType: userMetadata is Map<String, dynamic>
          ? _stringValue(userMetadata['account_type'])
          : null,
      accountStatus:
          _accountStatus(user, userMetadata) ??
          _stringValue(json['account_status']) ??
          _stringValue(json['accountStatus']),
      emailVerified: _emailVerified(user, userMetadata),
      firstName: _firstNameFromMetadata(userMetadata),
      accessToken: session is Map<String, dynamic>
          ? _stringValue(session['access_token'])
          : null,
      refreshToken: session is Map<String, dynamic>
          ? _stringValue(session['refresh_token'])
          : null,
    );
  }

  final bool success;
  final String? message;
  final String? userId;
  final String? userType;
  final String? accountStatus;
  final bool emailVerified;
  final String? firstName;
  final String? accessToken;
  final String? refreshToken;
}

bool _emailVerified(Object? user, Object? metadata) {
  if (user is Map<String, dynamic>) {
    final confirmedAt = user['email_confirmed_at'];
    if (confirmedAt is String && confirmedAt.trim().isNotEmpty) {
      return true;
    }
    if (user['email_verified'] == true) {
      return true;
    }
  }
  if (metadata is Map<String, dynamic>) {
    return metadata['email_verified'] == true ||
        metadata['email_confirmed'] == true;
  }
  return false;
}

String? _stringValue(Object? value) => value is String ? value : null;

String? _accountStatus(Object? user, Object? metadata) {
  final metadataStatus = metadata is Map<String, dynamic>
      ? _stringValue(metadata['account_status']) ??
            _stringValue(metadata['status'])
      : null;
  if (metadataStatus != null) {
    return metadataStatus;
  }

  if (user is Map<String, dynamic>) {
    return _stringValue(user['account_status']) ?? _stringValue(user['status']);
  }
  return null;
}

String? _firstNameFromMetadata(Object? metadata) {
  if (metadata is! Map<String, dynamic>) {
    return null;
  }

  final firstName = _stringValue(metadata['first_name'])?.trim();
  if (firstName?.isNotEmpty == true) {
    return firstName;
  }

  final fullName = _stringValue(metadata['full_name'])?.trim();
  if (fullName == null || fullName.isEmpty) {
    return null;
  }

  return fullName.split(RegExp(r'\s+')).first;
}
