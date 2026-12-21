import 'dart:convert';

import 'package:dawak/models/pharmacy_profile.dart';
import 'package:dawak/network/api_endpoints.dart';
import 'package:dawak/network/base_api.dart';
import 'package:dawak/storage/auth_session_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

enum PharmacyProfileFailure {
  missingSession,
  storage,
  connection,
  unauthorized,
  forbidden,
  invalidResponse,
  server,
}

class PharmacyProfileResult {
  const PharmacyProfileResult.success(this.profile, {this.message})
    : isSuccess = true,
      failure = null;

  const PharmacyProfileResult.failure(this.failure, {this.message})
    : isSuccess = false,
      profile = null;

  final bool isSuccess;
  final PharmacyProfile? profile;
  final PharmacyProfileFailure? failure;
  final String? message;
}

class PharmacyPasswordResult {
  const PharmacyPasswordResult.success({this.message})
    : isSuccess = true,
      failure = null;

  const PharmacyPasswordResult.failure(this.failure, {this.message})
    : isSuccess = false;

  final bool isSuccess;
  final PharmacyProfileFailure? failure;
  final String? message;
}

class PharmacyResponseResult {
  const PharmacyResponseResult.success({this.message})
    : isSuccess = true,
      failure = null;

  const PharmacyResponseResult.failure(this.failure, {this.message})
    : isSuccess = false;

  final bool isSuccess;
  final PharmacyProfileFailure? failure;
  final String? message;
}

class PharmacyRequestsInsights {
  const PharmacyRequestsInsights({
    this.total = 0,
    this.responded = 0,
    this.waitingForReply = 0,
  });

  final int total;
  final int responded;
  final int waitingForReply;
}

class PharmacyRequestsPageResult {
  const PharmacyRequestsPageResult.success({
    required this.requests,
    required this.page,
    required this.hasNextPage,
    required this.insights,
  }) : failure = null;

  const PharmacyRequestsPageResult.failure(this.failure)
    : requests = const [],
      page = 1,
      hasNextPage = false,
      insights = const PharmacyRequestsInsights();

  final List<Map<String, dynamic>> requests;
  final int page;
  final bool hasNextPage;
  final PharmacyRequestsInsights insights;
  final PharmacyProfileFailure? failure;

  bool get isSuccess => failure == null;
}

class PharmacyViewModel extends ChangeNotifier {
  PharmacyViewModel({
    BaseApi? api,
    AuthSessionStorage? sessionStorage,
    SupabaseClient? client,
  }) : _api = api ?? BaseApi(),
       _sessionStorage = sessionStorage ?? SecureAuthSessionStorage(),
       _supabaseClient = client;

  static const _profileImageBucket = 'patient_images';
  final BaseApi _api;
  final AuthSessionStorage _sessionStorage;
  final SupabaseClient? _supabaseClient;
  bool _isLoading = false;

  bool get isLoading => _isLoading;

  Future<PharmacyRequestsPageResult> getRequests({
    required int page,
    int limit = 10,
    String sort = 'latest',
    String responseStatus = 'all',
  }) async {
    try {
      final accessToken = await _sessionStorage.readAccessToken();
      if (accessToken?.trim().isNotEmpty != true) {
        return const PharmacyRequestsPageResult.failure(
          PharmacyProfileFailure.missingSession,
        );
      }

      final queryParameters = <String, String>{
        'page': '$page',
        'limit': '$limit',
      };
      if (sort != 'latest' || responseStatus != 'all') {
        queryParameters['sort'] = sort;
      }
      if (responseStatus != 'all') {
        queryParameters['responseStatus'] = responseStatus;
      }

      final endpoint = Uri(
        path: ApiEndpoints.pharmacyRequests,
        queryParameters: queryParameters,
      ).toString();
      final response = await _api.get(
        endpoint,
        headers: {'Authorization': 'Bearer ${accessToken!.trim()}'},
      );
      if (!_isSuccessfulStatus(response.statusCode)) {
        return PharmacyRequestsPageResult.failure(
          _failureTypeForStatus(response.statusCode),
        );
      }

      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic> || decoded['success'] != true) {
        return const PharmacyRequestsPageResult.failure(
          PharmacyProfileFailure.invalidResponse,
        );
      }
      final requests = decoded['requests'];
      final pagination = decoded['pagination'];
      final insights = decoded['insights'];

      if (requests is! List ||
          pagination is! Map<String, dynamic> ||
          pagination['page'] is! num ||
          pagination['hasNextPage'] is! bool) {
        return const PharmacyRequestsPageResult.failure(
          PharmacyProfileFailure.invalidResponse,
        );
      }

      final parsedRequests = <Map<String, dynamic>>[];
      for (final request in requests) {
        if (request is! Map || request['id'] == null) {
          return const PharmacyRequestsPageResult.failure(
            PharmacyProfileFailure.invalidResponse,
          );
        }
        parsedRequests.add(Map<String, dynamic>.from(request));
      }

      return PharmacyRequestsPageResult.success(
        requests: parsedRequests,
        page: (pagination['page'] as num).toInt(),
        hasNextPage: pagination['hasNextPage'] as bool,
        insights: insights is Map<String, dynamic>
            ? PharmacyRequestsInsights(
                total: insights['total'] is num
                    ? (insights['total'] as num).toInt()
                    : 0,
                responded: insights['responded'] is num
                    ? (insights['responded'] as num).toInt()
                    : 0,
                waitingForReply: insights['waiting_for_reply'] is num
                    ? (insights['waiting_for_reply'] as num).toInt()
                    : 0,
              )
            : const PharmacyRequestsInsights(),
      );
    } on PlatformException {
      return const PharmacyRequestsPageResult.failure(
        PharmacyProfileFailure.storage,
      );
    } on http.ClientException {
      return const PharmacyRequestsPageResult.failure(
        PharmacyProfileFailure.connection,
      );
    } on FormatException {
      return const PharmacyRequestsPageResult.failure(
        PharmacyProfileFailure.invalidResponse,
      );
    }
  }

  Future<PharmacyProfileResult> getProfile() async {
    if (_isLoading) {
      return const PharmacyProfileResult.failure(PharmacyProfileFailure.server);
    }

    _setLoading(true);
    try {
      final accessToken = await _sessionStorage.readAccessToken();
      if (accessToken?.trim().isNotEmpty != true) {
        return const PharmacyProfileResult.failure(
          PharmacyProfileFailure.missingSession,
        );
      }

      final response = await _api.get(
        ApiEndpoints.pharmacyProfile,
        headers: {'Authorization': 'Bearer $accessToken'},
      );
      if (!_isSuccessfulStatus(response.statusCode)) {
        return _failureForResponse(response);
      }

      return PharmacyProfileResult.success(
        PharmacyProfile.fromResponse(jsonDecode(response.body)),
        message: _messageFromBody(response.body),
      );
    } on PlatformException catch (error) {
      debugPrint('Could not read pharmacy session: $error');
      return const PharmacyProfileResult.failure(
        PharmacyProfileFailure.storage,
      );
    } on http.ClientException catch (error) {
      debugPrint('Pharmacy profile request failed: $error');
      return const PharmacyProfileResult.failure(
        PharmacyProfileFailure.connection,
      );
    } on FormatException catch (error) {
      debugPrint('Pharmacy profile response is invalid: $error');
      return const PharmacyProfileResult.failure(
        PharmacyProfileFailure.invalidResponse,
      );
    } finally {
      _setLoading(false);
    }
  }

  Future<PharmacyProfileResult> updateProfile({
    required PharmacyProfile currentProfile,
    required String name,
    required String description,
    required String phone,
    required String address,
    double? latitude,
    double? longitude,
    Uint8List? profileImageBytes,
    String? profileImageContentType,
  }) async {
    if (_isLoading) {
      return const PharmacyProfileResult.failure(PharmacyProfileFailure.server);
    }

    _setLoading(true);
    try {
      final credentials = await _readCredentials();
      if (credentials == null) {
        return const PharmacyProfileResult.failure(
          PharmacyProfileFailure.missingSession,
        );
      }

      final imageUrl = profileImageBytes == null
          ? currentProfile.image
          : await _uploadProfileImage(
              userId: credentials.userId,
              accessToken: credentials.accessToken,
              imageBytes: profileImageBytes,
              contentType: profileImageContentType,
            );
      final updatedProfile = currentProfile.copyWith(
        name: name.trim(),
        description: description.trim(),
        phone: phone.trim(),
        address: address.trim(),
        latitude: latitude,
        longitude: longitude,
        image: imageUrl,
      );
      final links = updatedProfile.links == null
          ? null
          : Map<String, dynamic>.fromEntries(
              updatedProfile.links!.entries.where(
                (entry) => entry.value != null,
              ),
            );
      final updateBody = <String, dynamic>{
        'name': updatedProfile.name,
        'description': updatedProfile.description,
        'phone': updatedProfile.phone,
        'address': updatedProfile.address,
        'latitude': updatedProfile.latitude,
        'longitude': updatedProfile.longitude,
        'image': updatedProfile.image,
        'links': links,
      }..removeWhere((_, value) => value == null);
      final response = await _api.patch(
        ApiEndpoints.pharmacyProfile,
        headers: {'Authorization': 'Bearer ${credentials.accessToken}'},
        body: updateBody,
      );
      if (!_isSuccessfulStatus(response.statusCode)) {
        return _failureForResponse(response);
      }

      if (response.body.trim().isEmpty) {
        return PharmacyProfileResult.success(updatedProfile);
      }

      final body = jsonDecode(response.body);
      if (body is! Map<String, dynamic> || body['success'] != true) {
        return PharmacyProfileResult.failure(
          PharmacyProfileFailure.invalidResponse,
          message: _messageFromBody(response.body),
        );
      }

      if (body['data'] == null) {
        return PharmacyProfileResult.success(
          updatedProfile,
          message: _messageFromBody(response.body),
        );
      }

      final returnedProfile = PharmacyProfile.fromResponse(body);
      return PharmacyProfileResult.success(
        returnedProfile.image == null && updatedProfile.image != null
            ? returnedProfile.copyWith(image: updatedProfile.image)
            : returnedProfile,
        message: _messageFromBody(response.body),
      );
    } on StorageException catch (error) {
      debugPrint(
        'Pharmacy profile image upload failed '
        '(${error.statusCode}): ${error.message}',
      );
      return PharmacyProfileResult.failure(
        PharmacyProfileFailure.server,
        message: error.message,
      );
    } on PlatformException catch (error) {
      debugPrint('Could not read pharmacy session: $error');
      return const PharmacyProfileResult.failure(
        PharmacyProfileFailure.storage,
      );
    } on http.ClientException catch (error) {
      debugPrint('Pharmacy profile update request failed: $error');
      return const PharmacyProfileResult.failure(
        PharmacyProfileFailure.connection,
      );
    } on FormatException catch (error) {
      debugPrint('Pharmacy profile update returned invalid data: $error');
      return const PharmacyProfileResult.failure(
        PharmacyProfileFailure.invalidResponse,
      );
    } finally {
      _setLoading(false);
    }
  }

  Future<PharmacyProfileResult> updateEmail({
    required PharmacyProfile currentProfile,
    required String email,
  }) async {
    if (_isLoading) {
      return const PharmacyProfileResult.failure(PharmacyProfileFailure.server);
    }

    _setLoading(true);
    try {
      final credentials = await _readCredentials();
      if (credentials == null) {
        return const PharmacyProfileResult.failure(
          PharmacyProfileFailure.missingSession,
        );
      }

      final updatedEmail = email.trim();
      final response = await _api.patch(
        ApiEndpoints.pharmacyProfileEmail,
        headers: {
          'Authorization': 'Bearer ${credentials.accessToken}',
          if (credentials.refreshToken?.isNotEmpty == true)
            'x-refresh-token': credentials.refreshToken!,
        },
        body: {'email': updatedEmail},
      );
      if (!_isSuccessfulStatus(response.statusCode)) {
        return _failureForResponse(response);
      }

      final responseMessage = _messageFromBody(response.body);
      if (response.body.trim().isNotEmpty) {
        final body = jsonDecode(response.body);
        if (body is! Map<String, dynamic>) {
          return const PharmacyProfileResult.failure(
            PharmacyProfileFailure.invalidResponse,
          );
        }
        if (body['success'] != true) {
          return PharmacyProfileResult.failure(
            PharmacyProfileFailure.server,
            message: responseMessage,
          );
        }
      }

      return PharmacyProfileResult.success(
        currentProfile.copyWith(email: updatedEmail),
        message: responseMessage,
      );
    } on PlatformException catch (error) {
      debugPrint('Could not read pharmacy session: $error');
      return const PharmacyProfileResult.failure(
        PharmacyProfileFailure.storage,
      );
    } on http.ClientException catch (error) {
      debugPrint('Pharmacy email update request failed: $error');
      return const PharmacyProfileResult.failure(
        PharmacyProfileFailure.connection,
      );
    } on FormatException catch (error) {
      debugPrint('Pharmacy email update returned invalid data: $error');
      return const PharmacyProfileResult.failure(
        PharmacyProfileFailure.invalidResponse,
      );
    } finally {
      _setLoading(false);
    }
  }

  Future<PharmacyProfileResult> verifyEmail({
    required PharmacyProfile currentProfile,
    required String email,
    required String otp,
  }) async {
    if (_isLoading) {
      return const PharmacyProfileResult.failure(PharmacyProfileFailure.server);
    }

    _setLoading(true);
    try {
      final credentials = await _readCredentials();
      if (credentials == null) {
        return const PharmacyProfileResult.failure(
          PharmacyProfileFailure.missingSession,
        );
      }

      final response = await _api.patch(
        ApiEndpoints.pharmacyVerifyEmail,
        headers: {
          'Authorization': 'Bearer ${credentials.accessToken}',
          if (credentials.refreshToken?.isNotEmpty == true)
            'x-refresh-token': credentials.refreshToken!,
        },
        body: {'email': email.trim(), 'otp': otp.trim()},
      );
      final message = _messageFromBody(response.body);
      if (!_isSuccessfulStatus(response.statusCode)) {
        return PharmacyProfileResult.failure(
          response.statusCode == 401
              ? PharmacyProfileFailure.unauthorized
              : PharmacyProfileFailure.server,
          message: message,
        );
      }

      final body = jsonDecode(response.body);
      if (body is! Map<String, dynamic> || body['success'] != true) {
        return PharmacyProfileResult.failure(
          PharmacyProfileFailure.server,
          message: message,
        );
      }
      return PharmacyProfileResult.success(
        currentProfile.copyWith(email: email.trim()),
        message: message,
      );
    } on PlatformException {
      return const PharmacyProfileResult.failure(
        PharmacyProfileFailure.storage,
      );
    } on http.ClientException {
      return const PharmacyProfileResult.failure(
        PharmacyProfileFailure.connection,
      );
    } on FormatException {
      return const PharmacyProfileResult.failure(
        PharmacyProfileFailure.invalidResponse,
      );
    } finally {
      _setLoading(false);
    }
  }

  Future<PharmacyPasswordResult> updatePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    if (_isLoading) {
      return const PharmacyPasswordResult.failure(
        PharmacyProfileFailure.server,
      );
    }

    _setLoading(true);
    try {
      final credentials = await _readCredentials();
      if (credentials == null) {
        return const PharmacyPasswordResult.failure(
          PharmacyProfileFailure.missingSession,
        );
      }

      final response = await _api.patch(
        ApiEndpoints.pharmacyProfilePassword,
        headers: {'Authorization': 'Bearer ${credentials.accessToken}'},
        body: {'currentPassword': currentPassword, 'newPassword': newPassword},
      );
      final responseMessage = _messageFromBody(response.body);
      if (!_isSuccessfulStatus(response.statusCode)) {
        return PharmacyPasswordResult.failure(
          _failureTypeForStatus(response.statusCode),
          message: responseMessage,
        );
      }

      if (response.body.trim().isEmpty) {
        return PharmacyPasswordResult.success(message: responseMessage);
      }

      final body = jsonDecode(response.body);
      if (body is! Map<String, dynamic>) {
        return const PharmacyPasswordResult.failure(
          PharmacyProfileFailure.invalidResponse,
        );
      }
      if (body['success'] != true) {
        return PharmacyPasswordResult.failure(
          PharmacyProfileFailure.server,
          message: responseMessage,
        );
      }
      return PharmacyPasswordResult.success(message: responseMessage);
    } on PlatformException catch (error) {
      debugPrint('Could not read pharmacy session: $error');
      return const PharmacyPasswordResult.failure(
        PharmacyProfileFailure.storage,
      );
    } on http.ClientException catch (error) {
      debugPrint('Pharmacy password update request failed: $error');
      return const PharmacyPasswordResult.failure(
        PharmacyProfileFailure.connection,
      );
    } on FormatException catch (error) {
      debugPrint('Pharmacy password update returned invalid data: $error');
      return const PharmacyPasswordResult.failure(
        PharmacyProfileFailure.invalidResponse,
      );
    } finally {
      _setLoading(false);
    }
  }

  Future<PharmacyResponseResult> submitRequestResponse({
    required int requestId,
    required int price,
    required int amount,
    required String notes,
  }) async {
    return _postRequestResponse({
      'request_id': requestId,
      'price': price,
      'amount': amount,
      'notes': notes,
      'status': true,
    });
  }

  Future<PharmacyResponseResult> cancelRequestResponse({
    required int requestId,
  }) async {
    return _postRequestResponse({
      'request_id': requestId,
      'price': 1,
      'amount': 1,
      'notes': "",
      'status': false,
    });
  }

  Future<PharmacyResponseResult> _postRequestResponse(
    Map<String, dynamic> requestBody,
  ) async {
    if (_isLoading) {
      return const PharmacyResponseResult.failure(
        PharmacyProfileFailure.server,
      );
    }

    _setLoading(true);
    try {
      final accessToken = await _sessionStorage.readAccessToken();
      if (accessToken?.trim().isNotEmpty != true) {
        return const PharmacyResponseResult.failure(
          PharmacyProfileFailure.missingSession,
        );
      }

      final response = await _api.post(
        ApiEndpoints.createRequestResponse,
        headers: {'Authorization': 'Bearer $accessToken'},
        body: requestBody,
      );

      final responseMessage = _messageFromBody(response.body);
      if (!_isSuccessfulStatus(response.statusCode)) {
        return PharmacyResponseResult.failure(
          _failureTypeForStatus(response.statusCode),
          message: responseMessage,
        );
      }

      final body = jsonDecode(response.body);
      if (body is! Map<String, dynamic>) {
        return const PharmacyResponseResult.failure(
          PharmacyProfileFailure.invalidResponse,
        );
      }
      if (body['success'] != true) {
        return PharmacyResponseResult.failure(
          PharmacyProfileFailure.server,
          message: responseMessage,
        );
      }

      return PharmacyResponseResult.success(message: responseMessage);
    } on PlatformException catch (error) {
      debugPrint('Could not read pharmacy session: $error');
      return const PharmacyResponseResult.failure(
        PharmacyProfileFailure.storage,
      );
    } on http.ClientException catch (error) {
      debugPrint('Pharmacy response request failed: $error');
      return const PharmacyResponseResult.failure(
        PharmacyProfileFailure.connection,
      );
    } on FormatException catch (error) {
      debugPrint('Pharmacy response returned invalid data: $error');
      return const PharmacyResponseResult.failure(
        PharmacyProfileFailure.invalidResponse,
      );
    } finally {
      _setLoading(false);
    }
  }

  Future<String> _uploadProfileImage({
    required String userId,
    required String accessToken,
    required Uint8List imageBytes,
    required String? contentType,
  }) async {
    final storage = (_supabaseClient ?? Supabase.instance.client).storage;
    storage.setAuth(accessToken);

    final imageStorage = storage.from(_profileImageBucket);
    await imageStorage.uploadBinary(
      userId,
      imageBytes,
      fileOptions: FileOptions(
        cacheControl: '0',
        contentType: contentType ?? 'image/jpeg',
        upsert: true,
      ),
    );
    return imageStorage.getPublicUrl(userId);
  }

  Future<_PharmacyCredentials?> _readCredentials() async {
    final accessToken = await _sessionStorage.readAccessToken();
    final refreshToken = await _sessionStorage.readRefreshToken();
    final userId = await _sessionStorage.readUserId();
    if (accessToken?.trim().isEmpty != false ||
        userId?.trim().isEmpty != false) {
      return null;
    }
    return _PharmacyCredentials(accessToken!, userId!, refreshToken);
  }

  PharmacyProfileResult _failureForResponse(http.Response response) {
    return PharmacyProfileResult.failure(
      _failureTypeForStatus(response.statusCode),
      message: _messageFromBody(response.body),
    );
  }

  PharmacyProfileFailure _failureTypeForStatus(int statusCode) {
    return switch (statusCode) {
      401 => PharmacyProfileFailure.unauthorized,
      403 => PharmacyProfileFailure.forbidden,
      _ => PharmacyProfileFailure.server,
    };
  }

  String? _messageFromBody(String body) {
    if (body.trim().isEmpty) {
      return null;
    }
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic> && decoded['message'] is String) {
        final message = (decoded['message'] as String).trim();
        return message.isEmpty ? null : message;
      }
    } on FormatException {
      return null;
    }
    return null;
  }

  bool _isSuccessfulStatus(int statusCode) =>
      statusCode >= 200 && statusCode < 300;

  void _setLoading(bool value) {
    _isLoading = value;
    notifyListeners();
  }

  @override
  void dispose() {
    _api.close();
    super.dispose();
  }
}

class _PharmacyCredentials {
  const _PharmacyCredentials(this.accessToken, this.userId, this.refreshToken);

  final String accessToken;
  final String userId;
  final String? refreshToken;
}
