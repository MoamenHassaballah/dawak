import 'dart:convert';

import 'package:http/http.dart' as http;

class PharmacyListItem {
  const PharmacyListItem({
    required this.id,
    this.name,
    this.address,
    this.phone,
    this.imageUrl,
    this.latitude,
    this.longitude,
  });

  factory PharmacyListItem.fromJson(Object? json) {
    if (json is! Map<String, dynamic>) {
      throw const FormatException('Pharmacy entry is invalid.');
    }

    final id = json['id'];
    if (id is! String || id.trim().isEmpty) {
      throw const FormatException('Pharmacy ID is invalid.');
    }

    return PharmacyListItem(
      id: id,
      name: _optionalString(json, 'name'),
      address: _optionalString(json, 'address'),
      phone: _optionalString(json, 'phone'),
      imageUrl: _optionalString(json, 'image'),
      latitude: _optionalDouble(json, 'latitude'),
      longitude: _optionalDouble(json, 'longitude'),
    );
  }

  final String id;
  final String? name;
  final String? address;
  final String? phone;
  final String? imageUrl;
  final double? latitude;
  final double? longitude;
}

class PharmacyPageResponse {
  const PharmacyPageResponse({
    required this.pharmacies,
    required this.page,
    required this.hasNextPage,
  });

  factory PharmacyPageResponse.fromResponse(http.Response response) {
    final decoded = jsonDecode(response.body);
    if (decoded is! Map<String, dynamic> || decoded['success'] != true) {
      throw const FormatException('Pharmacy list response is invalid.');
    }

    final rawPharmacies = decoded['pharmacies'];
    final pagination = decoded['pagination'];
    if (rawPharmacies is! List ||
        pagination is! Map<String, dynamic> ||
        pagination['page'] is! num ||
        pagination['hasNextPage'] is! bool) {
      throw const FormatException('Pharmacy list pagination is invalid.');
    }

    return PharmacyPageResponse(
      pharmacies: rawPharmacies.map(PharmacyListItem.fromJson).toList(),
      page: (pagination['page'] as num).toInt(),
      hasNextPage: pagination['hasNextPage'] as bool,
    );
  }

  final List<PharmacyListItem> pharmacies;
  final int page;
  final bool hasNextPage;
}

String? _optionalString(Map<String, dynamic> data, String key) {
  final value = data[key];
  if (value == null) {
    return null;
  }
  if (value is! String) {
    throw FormatException('Pharmacy $key is invalid.');
  }
  return value;
}

double? _optionalDouble(Map<String, dynamic> data, String key) {
  final value = data[key];
  if (value == null) {
    return null;
  }
  if (value is! num) {
    throw FormatException('Pharmacy $key is invalid.');
  }
  return value.toDouble();
}
