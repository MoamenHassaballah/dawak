import 'dart:convert';

import 'package:dawak/network/api_endpoints.dart';
import 'package:dawak/network/base_api.dart';
import 'package:dawak/storage/auth_session_storage.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

enum PatientRequestsFailure {
  missingSession,
  storage,
  connection,
  unauthorized,
  forbidden,
  invalidResponse,
  server,
}

class PatientRequestsPageResult {
  const PatientRequestsPageResult.success({
    required this.requests,
    required this.page,
    required this.hasNextPage,
  }) : failure = null;

  const PatientRequestsPageResult.failure(this.failure)
    : requests = const [],
      page = 1,
      hasNextPage = false;

  final List<Map<String, dynamic>> requests;
  final int page;
  final bool hasNextPage;
  final PatientRequestsFailure? failure;

  bool get isSuccess => failure == null;
}

class PatientRequestDetailsResult {
  const PatientRequestDetailsResult.success(this.request) : failure = null;

  const PatientRequestDetailsResult.failure(this.failure) : request = null;

  final Map<String, dynamic>? request;
  final PatientRequestsFailure? failure;

  bool get isSuccess => failure == null && request != null;
}

class PatientRequestsRepository {
  PatientRequestsRepository({BaseApi? api, AuthSessionStorage? sessionStorage})
    : _api = api ?? BaseApi(),
      _ownsApi = api == null,
      _sessionStorage = sessionStorage ?? SecureAuthSessionStorage();

  static const pageSize = 20;

  final BaseApi _api;
  final bool _ownsApi;
  final AuthSessionStorage _sessionStorage;

  Future<PatientRequestDetailsResult> getRequestDetails({
    required Object requestId,
  }) async {
    try {
      final accessToken = await _sessionStorage.readAccessToken();
      if (accessToken?.trim().isNotEmpty != true) {
        return const PatientRequestDetailsResult.failure(
          PatientRequestsFailure.missingSession,
        );
      }

      final response = await _api.get(
        '${ApiEndpoints.patientRequestDetails}/${Uri.encodeComponent(requestId.toString())}',
        headers: {'Authorization': 'Bearer ${accessToken!.trim()}'},
      );
      if (response.statusCode == 401) {
        return const PatientRequestDetailsResult.failure(
          PatientRequestsFailure.unauthorized,
        );
      }
      if (response.statusCode == 403) {
        return const PatientRequestDetailsResult.failure(
          PatientRequestsFailure.forbidden,
        );
      }
      if (response.statusCode < 200 || response.statusCode >= 300) {
        return const PatientRequestDetailsResult.failure(
          PatientRequestsFailure.server,
        );
      }

      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic> ||
          (decoded['message'] != true && decoded['status'] != true)) {
        return const PatientRequestDetailsResult.failure(
          PatientRequestsFailure.invalidResponse,
        );
      }
      final data = decoded['data'];
      if (data is! Map) {
        return const PatientRequestDetailsResult.failure(
          PatientRequestsFailure.invalidResponse,
        );
      }

      final request = Map<String, dynamic>.from(data);
      request['visited_pharmacies'] = _normalizeMapList(
        request['visited_pharmacies'],
      );
      request['responses'] = _normalizeMapList(request['responses']);
      return PatientRequestDetailsResult.success(request);
    } on PlatformException {
      return const PatientRequestDetailsResult.failure(
        PatientRequestsFailure.storage,
      );
    } on http.ClientException {
      return const PatientRequestDetailsResult.failure(
        PatientRequestsFailure.connection,
      );
    } on FormatException {
      return const PatientRequestDetailsResult.failure(
        PatientRequestsFailure.invalidResponse,
      );
    }
  }

  List<Map<String, dynamic>> _normalizeMapList(Object? value) {
    if (value == null) return <Map<String, dynamic>>[];
    if (value is! List || value.any((item) => item is! Map)) {
      return <Map<String, dynamic>>[];
    }
    return value.map((item) => Map<String, dynamic>.from(item as Map)).toList();
  }

  Future<PatientRequestsPageResult> getRequests({
    required int page,
    required bool today,
    int limit = pageSize,
  }) async {
    try {
      final accessToken = await _sessionStorage.readAccessToken();
      if (accessToken?.trim().isNotEmpty != true) {
        return const PatientRequestsPageResult.failure(
          PatientRequestsFailure.missingSession,
        );
      }

      final endpoint = Uri(
        path: ApiEndpoints.patientRequests,
        queryParameters: {
          if (today) 'today': 'true',
          'page': '$page',
          'limit': '$limit',
        },
      ).toString();
      final response = await _api.get(
        endpoint,
        headers: {'Authorization': 'Bearer ${accessToken!.trim()}'},
      );
      if (response.statusCode == 401) {
        return const PatientRequestsPageResult.failure(
          PatientRequestsFailure.unauthorized,
        );
      }
      if (response.statusCode == 403) {
        return const PatientRequestsPageResult.failure(
          PatientRequestsFailure.forbidden,
        );
      }
      if (response.statusCode < 200 || response.statusCode >= 300) {
        return const PatientRequestsPageResult.failure(
          PatientRequestsFailure.server,
        );
      }

      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic> || decoded['success'] != true) {
        return const PatientRequestsPageResult.failure(
          PatientRequestsFailure.invalidResponse,
        );
      }
      final requests = decoded['requests'];
      final pagination = decoded['pagination'];
      if (requests is! List ||
          pagination is! Map<String, dynamic> ||
          pagination['page'] is! num ||
          pagination['hasNextPage'] is! bool) {
        return const PatientRequestsPageResult.failure(
          PatientRequestsFailure.invalidResponse,
        );
      }

      final parsedRequests = <Map<String, dynamic>>[];
      for (final request in requests) {
        if (request is! Map) {
          return const PatientRequestsPageResult.failure(
            PatientRequestsFailure.invalidResponse,
          );
        }
        final requestMap = Map<String, dynamic>.from(request);
        if (requestMap['id'] == null) {
          return const PatientRequestsPageResult.failure(
            PatientRequestsFailure.invalidResponse,
          );
        }

        final responses = requestMap['responses'];
        if (responses != null) {
          if (responses is! List || responses.any((item) => item is! Map)) {
            return const PatientRequestsPageResult.failure(
              PatientRequestsFailure.invalidResponse,
            );
          }
          requestMap['responses'] = responses
              .map((item) => Map<String, dynamic>.from(item as Map))
              .toList();
        } else {
          requestMap['responses'] = <Map<String, dynamic>>[];
        }
        parsedRequests.add(requestMap);
      }

      return PatientRequestsPageResult.success(
        requests: parsedRequests,
        page: (pagination['page'] as num).toInt(),
        hasNextPage: pagination['hasNextPage'] as bool,
      );
    } on PlatformException {
      return const PatientRequestsPageResult.failure(
        PatientRequestsFailure.storage,
      );
    } on http.ClientException {
      return const PatientRequestsPageResult.failure(
        PatientRequestsFailure.connection,
      );
    } on FormatException {
      return const PatientRequestsPageResult.failure(
        PatientRequestsFailure.invalidResponse,
      );
    }
  }

  void dispose() {
    if (_ownsApi) {
      _api.close();
    }
  }
}
