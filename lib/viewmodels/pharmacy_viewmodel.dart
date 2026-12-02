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
        image: imageUrl,
      );
      final response = await _api.patch(
        ApiEndpoints.pharmacyProfile,
        headers: {'Authorization': 'Bearer ${credentials.accessToken}'},
        body: {
          'name': updatedProfile.name,
          'description': updatedProfile.description,
          'phone': updatedProfile.phone,
          'address': updatedProfile.address,
          'latitude': updatedProfile.latitude,
          'longitude': updatedProfile.longitude,
          'image': updatedProfile.image,
          'links': updatedProfile.links,
        },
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
    final userId = await _sessionStorage.readUserId();
    if (accessToken?.trim().isEmpty != false ||
        userId?.trim().isEmpty != false) {
      return null;
    }
    return _PharmacyCredentials(accessToken!, userId!);
  }

  PharmacyProfileResult _failureForResponse(http.Response response) {
    final failure = switch (response.statusCode) {
      401 => PharmacyProfileFailure.unauthorized,
      403 => PharmacyProfileFailure.forbidden,
      _ => PharmacyProfileFailure.server,
    };
    return PharmacyProfileResult.failure(
      failure,
      message: _messageFromBody(response.body),
    );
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
  const _PharmacyCredentials(this.accessToken, this.userId);

  final String accessToken;
  final String userId;
}
