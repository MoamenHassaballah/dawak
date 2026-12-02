class PharmacyProfile {
  const PharmacyProfile({
    required this.id,
    required this.name,
    required this.email,
    required this.phone,
    required this.address,
    required this.status,
    this.description,
    this.image,
    this.links,
    this.createdAt,
    this.lastModified,
    this.latitude,
    this.longitude,
  });

  factory PharmacyProfile.fromResponse(Object? json) {
    if (json is! Map<String, dynamic> || json['success'] != true) {
      throw const FormatException('Pharmacy profile response is invalid.');
    }

    final data = json['data'];
    if (data is! Map<String, dynamic>) {
      throw const FormatException('Pharmacy profile data is missing.');
    }

    return PharmacyProfile(
      id: _requiredString(data, 'id'),
      name: _requiredString(data, 'name'),
      email: _requiredString(data, 'email'),
      phone: _requiredString(data, 'phone'),
      address: _requiredString(data, 'address'),
      status: _requiredString(data, 'status'),
      description: _optionalString(data, 'description'),
      image: _optionalString(data, 'image'),
      links: _optionalMap(data, 'links'),
      createdAt: _optionalString(data, 'created_at'),
      lastModified: _optionalString(data, 'last_modified'),
      latitude: _optionalDouble(data, 'latitude'),
      longitude: _optionalDouble(data, 'longitude'),
    );
  }

  final String id;
  final String name;
  final String email;
  final String phone;
  final String address;
  final String status;
  final String? description;
  final String? image;
  final Map<String, dynamic>? links;
  final String? createdAt;
  final String? lastModified;
  final double? latitude;
  final double? longitude;

  PharmacyProfile copyWith({
    String? name,
    String? email,
    String? phone,
    String? address,
    String? description,
    String? image,
    Map<String, dynamic>? links,
    double? latitude,
    double? longitude,
    String? status,
    String? lastModified,
  }) {
    return PharmacyProfile(
      id: id,
      name: name ?? this.name,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      address: address ?? this.address,
      status: status ?? this.status,
      description: description ?? this.description,
      image: image ?? this.image,
      links: links ?? this.links,
      createdAt: createdAt,
      lastModified: lastModified ?? this.lastModified,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
    );
  }
}

String _requiredString(Map<String, dynamic> data, String key) {
  final value = data[key];
  if (value is! String || value.trim().isEmpty) {
    throw FormatException('Pharmacy profile $key is invalid.');
  }
  return value;
}

String? _optionalString(Map<String, dynamic> data, String key) {
  final value = data[key];
  if (value == null) {
    return null;
  }
  if (value is! String) {
    throw FormatException('Pharmacy profile $key is invalid.');
  }
  return value;
}

double? _optionalDouble(Map<String, dynamic> data, String key) {
  final value = data[key];
  if (value == null) {
    return null;
  }
  if (value is! num) {
    throw FormatException('Pharmacy profile $key is invalid.');
  }
  return value.toDouble();
}

Map<String, dynamic>? _optionalMap(Map<String, dynamic> data, String key) {
  final value = data[key];
  if (value == null) {
    return null;
  }
  if (value is! Map<String, dynamic>) {
    throw FormatException('Pharmacy profile $key is invalid.');
  }
  return value;
}
