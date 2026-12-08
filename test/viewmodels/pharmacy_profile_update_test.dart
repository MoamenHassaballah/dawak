import 'dart:convert';
import 'dart:typed_data';

import 'package:dawak/models/pharmacy_profile.dart';
import 'package:dawak/network/base_api.dart';
import 'package:dawak/storage/auth_session_storage.dart';
import 'package:dawak/viewmodels/pharmacy_viewmodel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  test('patches the pharmacy email with the authenticated request', () async {
    const accessToken = 'pharmacy-access-token';
    final viewModel = PharmacyViewModel(
      api: BaseApi(
        client: MockClient((request) async {
          expect(request.method, 'PATCH');
          expect(request.url.path, '/pharmacy/profile/email');
          expect(request.headers['Authorization'], 'Bearer $accessToken');
          expect(jsonDecode(request.body), {'email': 'newemail@example.com'});
          return http.Response(
            jsonEncode({
              'success': true,
              'message': 'Email updated successfully.',
            }),
            200,
          );
        }),
      ),
      sessionStorage: _MemoryAuthSessionStorage('pharmacy-id', accessToken),
    );
    addTearDown(viewModel.dispose);

    final result = await viewModel.updateEmail(
      currentProfile: _profile(),
      email: ' newemail@example.com ',
    );

    expect(result.isSuccess, isTrue);
    expect(result.profile?.email, 'newemail@example.com');
    expect(result.profile?.name, 'Old name');
  });

  test(
    'patches the pharmacy password with the authenticated request',
    () async {
      const accessToken = 'pharmacy-access-token';
      final viewModel = PharmacyViewModel(
        api: BaseApi(
          client: MockClient((request) async {
            expect(request.method, 'PATCH');
            expect(request.url.path, '/pharmacy/profile/password');
            expect(request.headers['Authorization'], 'Bearer $accessToken');
            expect(jsonDecode(request.body), {
              'currentPassword': 'OldPassword123',
              'newPassword': 'NewPassword123',
            });
            return http.Response(
              jsonEncode({
                'success': true,
                'message': 'Password updated successfully.',
              }),
              200,
            );
          }),
        ),
        sessionStorage: _MemoryAuthSessionStorage('pharmacy-id', accessToken),
      );
      addTearDown(viewModel.dispose);

      final result = await viewModel.updatePassword(
        currentPassword: 'OldPassword123',
        newPassword: 'NewPassword123',
      );

      expect(result.isSuccess, isTrue);
      expect(result.message, 'Password updated successfully.');
    },
  );

  test('posts the pharmacy response using the expected request body', () async {
    const accessToken = 'pharmacy-access-token';
    final viewModel = PharmacyViewModel(
      api: BaseApi(
        client: MockClient((request) async {
          expect(request.method, 'POST');
          expect(request.url.path, '/requests/response');
          expect(request.headers['Authorization'], 'Bearer $accessToken');
          expect(jsonDecode(request.body), {
            'request_id': 47,
            'price': 150,
            'amount': 2,
            'notes': 'Medicine is available. Ready for pickup.',
            'status': true,
          });
          return http.Response.bytes(
            utf8.encode(
              jsonEncode({
                'success': true,
                'message': 'تم إرسال عرض الصيدلية بنجاح.',
                'response': {
                  'id': 13,
                  'request_id': 47,
                  'price': 150,
                  'amount': 2,
                  'notes': 'Medicine is available. Ready for pickup.',
                  'status': true,
                },
              }),
            ),
            201,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }),
      ),
      sessionStorage: _MemoryAuthSessionStorage('pharmacy-id', accessToken),
    );
    addTearDown(viewModel.dispose);

    final result = await viewModel.submitRequestResponse(
      requestId: 47,
      price: 150,
      amount: 2,
      notes: 'Medicine is available. Ready for pickup.',
    );

    expect(result.isSuccess, isTrue);
    expect(result.message, 'تم إرسال عرض الصيدلية بنجاح.');
    expect(viewModel.isLoading, isFalse);
  });

  test('uploads the image before PATCHing pharmacy profile data', () async {
    const userId = 'pharmacy-id';
    const accessToken = 'pharmacy-access-token';
    const imageUrl =
        'https://project.supabase.co/storage/v1/object/public/patient_images/$userId';
    var uploadCompleted = false;

    final supabaseClient = SupabaseClient(
      'https://project.supabase.co',
      'test-publishable-key',
      httpClient: MockClient((request) async {
        expect(request.method, 'POST');
        expect(request.url.path, '/storage/v1/object/patient_images/$userId');
        expect(request.headers['Authorization'], 'Bearer $accessToken');
        expect(request.headers['x-upsert'], 'true');
        expect(
          String.fromCharCodes(request.bodyBytes).toLowerCase(),
          contains('content-type: image/png'),
        );
        expect(request.bodyBytes, contains(137));
        uploadCompleted = true;
        return http.Response(
          jsonEncode({'Key': 'patient_images/$userId'}),
          200,
        );
      }),
    );
    addTearDown(supabaseClient.dispose);

    final viewModel = PharmacyViewModel(
      api: BaseApi(
        client: MockClient((request) async {
          expect(uploadCompleted, isTrue);
          expect(request.method, 'PATCH');
          expect(request.url.path, '/pharmacy/profile');
          expect(request.headers['Authorization'], 'Bearer $accessToken');
          expect(jsonDecode(request.body), {
            'name': 'Dawak Pharmacy',
            'description': 'Your trusted pharmacy',
            'phone': '+201012345678',
            'address': 'Assiut, Egypt',
            'latitude': 27.18096,
            'longitude': 31.18368,
            'image': imageUrl,
            'links': {
              'facebook': 'https://facebook.com/pharmacy',
              'instagram': 'https://instagram.com/pharmacy',
              'website': 'https://pharmacy.com',
            },
          });
          return http.Response(
            jsonEncode({
              'success': true,
              'message': 'Pharmacy profile updated successfully.',
              'data': {
                'created_at': '2026-11-27T22:30:23.588007+00:00',
                'last_modified': '2026-12-02T02:07:34.608+00:00',
                'name': 'Dawak Pharmacy',
                'description': 'Your trusted pharmacy',
                'email': 'test_ph@gmail.com',
                'image': null,
                'phone': '+201012345678',
                'address': 'Assiut, Egypt',
                'latitude': 27.18096,
                'longitude': 31.18368,
                'status': 'active',
                'legal_docs': null,
                'links': {
                  'facebook': 'https://facebook.com/pharmacy',
                  'instagram': 'https://instagram.com/pharmacy',
                  'website': 'https://pharmacy.com',
                },
                'id': userId,
              },
            }),
            200,
          );
        }),
      ),
      sessionStorage: _MemoryAuthSessionStorage(userId, accessToken),
      client: supabaseClient,
    );
    addTearDown(viewModel.dispose);

    final result = await viewModel.updateProfile(
      currentProfile: _profile(),
      name: 'Dawak Pharmacy',
      description: 'Your trusted pharmacy',
      phone: '+201012345678',
      address: 'Assiut, Egypt',
      profileImageBytes: Uint8List.fromList([137, 80, 78, 71]),
      profileImageContentType: 'image/png',
    );

    expect(result.isSuccess, isTrue);
    expect(result.profile?.image, imageUrl);
    expect(result.profile?.links?['website'], 'https://pharmacy.com');
  });

  test('keeps the existing image when no replacement is selected', () async {
    const imageUrl = 'https://existing.example/pharmacy-image';
    final viewModel = PharmacyViewModel(
      api: BaseApi(
        client: MockClient((request) async {
          expect(request.method, 'PATCH');
          expect(jsonDecode(request.body), {
            'name': 'Dawak Pharmacy',
            'description': '',
            'phone': '+201012345678',
            'address': 'Assiut, Egypt',
            'image': imageUrl,
            'links': {'instagram': 'https://instagram.com/pharmacy'},
          });
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'name': 'Dawak Pharmacy',
                'description': null,
                'email': 'test_ph@gmail.com',
                'image': null,
                'phone': '+201012345678',
                'address': 'Assiut, Egypt',
                'latitude': null,
                'longitude': null,
                'status': 'active',
                'links': null,
                'id': 'pharmacy-id',
              },
            }),
            200,
          );
        }),
      ),
      sessionStorage: _MemoryAuthSessionStorage(
        'pharmacy-id',
        'pharmacy-access-token',
      ),
    );
    addTearDown(viewModel.dispose);

    final result = await viewModel.updateProfile(
      currentProfile: const PharmacyProfile(
        id: 'pharmacy-id',
        name: 'Old name',
        email: 'test_ph@gmail.com',
        phone: '+201000000000',
        address: 'Old address',
        status: 'active',
        links: {
          'facebook': null,
          'instagram': 'https://instagram.com/pharmacy',
        },
      ).copyWith(image: imageUrl),
      name: 'Dawak Pharmacy',
      description: '',
      phone: '+201012345678',
      address: 'Assiut, Egypt',
    );

    expect(result.isSuccess, isTrue);
    expect(result.profile?.image, imageUrl);
  });
}

PharmacyProfile _profile() {
  return const PharmacyProfile(
    id: 'pharmacy-id',
    name: 'Old name',
    email: 'test_ph@gmail.com',
    phone: '+201000000000',
    address: 'Old address',
    status: 'active',
    description: 'Old description',
    latitude: 27.18096,
    longitude: 31.18368,
    links: {
      'facebook': 'https://facebook.com/pharmacy',
      'instagram': 'https://instagram.com/pharmacy',
      'website': 'https://pharmacy.com',
    },
  );
}

class _MemoryAuthSessionStorage implements AuthSessionStorage {
  _MemoryAuthSessionStorage(this.userId, this.accessToken);

  final String userId;
  final String accessToken;

  @override
  Future<String?> readAccessToken() async => accessToken;

  @override
  Future<String?> readRefreshToken() async => null;

  @override
  Future<String?> readUserId() async => userId;

  @override
  Future<String?> readUserType() async => 'pharmacy';

  @override
  Future<String?> readFirstName() async => 'Dawak Pharmacy';

  @override
  Future<String?> readAccountStatus() async => 'active';

  @override
  Future<void> clearSession() async {}

  @override
  Future<void> saveSession({
    required String accessToken,
    required String? refreshToken,
    required String userId,
    required String userType,
    required String? firstName,
    required String? accountStatus,
  }) async {}
}
