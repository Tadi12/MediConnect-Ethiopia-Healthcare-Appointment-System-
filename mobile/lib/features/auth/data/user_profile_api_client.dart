import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../../core/config/api_config.dart';
import '../domain/user_profile.dart';

abstract class UserProfileGateway {
  Future<UserProfile> getMyProfile({required String accessToken});

  /// Sends only the provided [patch] entries; explicit `null` values clear
  /// nullable fields (photo, gender, address, emergency contacts, job title).
  Future<UserProfile> updateMyProfile({
    required String accessToken,
    required Map<String, Object?> patch,
  });

  Future<UserProfile> uploadMyAvatar({
    required String accessToken,
    required String mimeType,
    required List<int> bytes,
  });
}

class UserProfileApiClient implements UserProfileGateway {
  UserProfileApiClient({http.Client? client, String? baseUrl})
    : _client = client ?? http.Client(),
      _baseUrl = baseUrl ?? ApiConfig.baseUrl;

  final http.Client _client;
  final String _baseUrl;

  Map<String, String> _headers(String accessToken) => {
    'Content-Type': 'application/json',
    'Authorization': 'Bearer $accessToken',
  };

  UserProfile _parse(http.Response res, String fallback) {
    final decoded = jsonDecode(res.body);
    final data = decoded is Map<String, dynamic>
        ? decoded
        : <String, dynamic>{};
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception((data['error'] as String?) ?? fallback);
    }
    return UserProfile.fromJson(data);
  }

  @override
  Future<UserProfile> getMyProfile({required String accessToken}) async {
    final res = await _client.get(
      Uri.parse('$_baseUrl/auth/me/profile'),
      headers: {'Authorization': 'Bearer $accessToken'},
    );
    return _parse(res, 'Could not load your profile.');
  }

  @override
  Future<UserProfile> updateMyProfile({
    required String accessToken,
    required Map<String, Object?> patch,
  }) async {
    final res = await _client.patch(
      Uri.parse('$_baseUrl/auth/me/profile'),
      headers: _headers(accessToken),
      body: jsonEncode(patch),
    );
    return _parse(res, 'Could not update your profile.');
  }

  @override
  Future<UserProfile> uploadMyAvatar({
    required String accessToken,
    required String mimeType,
    required List<int> bytes,
  }) async {
    final res = await _client.post(
      Uri.parse('$_baseUrl/auth/me/avatar'),
      headers: _headers(accessToken),
      body: jsonEncode({
        'mimeType': mimeType,
        'dataBase64': base64Encode(bytes),
      }),
    );
    return _parse(res, 'Could not upload profile picture.');
  }
}
