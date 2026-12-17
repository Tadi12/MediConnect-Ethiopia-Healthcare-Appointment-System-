import 'dart:convert';
import 'package:http/http.dart' as http;
import '../../../core/config/api_config.dart';
import '../domain/auth_models.dart';

class AuthApiException implements Exception {
  AuthApiException(this.message, {this.code, this.statusCode});
  final String message;
  final String? code;
  final int? statusCode;
}

abstract class AuthGateway {
  Future<void> register({
    required String fullName,
    String? phone,
    required String email,
    required String password,
    String? role,
  });

  Future<void> verifyOtp({
    required String email,
    required String otpCode,
  });

  Future<void> resendOtp({required String email});

  Future<AuthSession> login({
    required String identifier,
    required String password,
  });

  Future<AuthUser> me({required String accessToken});

  Future<AuthSession> refresh({required String refreshToken});

  Future<void> logout({
    required String accessToken,
    required String refreshToken,
  });

  Future<void> forgotPassword({required String email});

  Future<void> resetPassword({
    required String email,
    required String otpCode,
    required String newPassword,
  });
}

class AuthApiClient implements AuthGateway {
  AuthApiClient({http.Client? client, String? baseUrl})
      : _client = client ?? http.Client(),
        _baseUrl = baseUrl ?? ApiConfig.baseUrl;

  final http.Client _client;
  final String _baseUrl;

  Future<Map<String, dynamic>> _post(
    String path,
    Map<String, dynamic> body, {
    String? bearerToken,
  }) async {
    final uri = Uri.parse('$_baseUrl$path');
    final headers = <String, String>{
      'Content-Type': 'application/json',
      if (bearerToken != null) 'Authorization': 'Bearer $bearerToken',
    };
    final res = await _client.post(uri, headers: headers, body: jsonEncode(body));
    final decoded = res.body.isNotEmpty
        ? jsonDecode(res.body) as Map<String, dynamic>
        : <String, dynamic>{};

    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw AuthApiException(
        (decoded['error'] as String?) ?? 'Could not complete request. Try again.',
        code: decoded['code'] as String?,
        statusCode: res.statusCode,
      );
    }
    return decoded;
  }

  Future<Map<String, dynamic>> _get(
    String path, {
    String? bearerToken,
  }) async {
    final uri = Uri.parse('$_baseUrl$path');
    final headers = <String, String>{
      if (bearerToken != null) 'Authorization': 'Bearer $bearerToken',
    };
    final res = await _client.get(uri, headers: headers);
    final decoded = res.body.isNotEmpty
        ? jsonDecode(res.body) as Map<String, dynamic>
        : <String, dynamic>{};

    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw AuthApiException(
        (decoded['error'] as String?) ?? 'Could not complete request. Try again.',
        code: decoded['code'] as String?,
        statusCode: res.statusCode,
      );
    }
    return decoded;
  }

  @override
  Future<void> register({
    required String fullName,
    String? phone,
    required String email,
    required String password,
    String? role,
  }) async {
    await _post('/auth/register', {
      'fullName': fullName,
      if (phone != null && phone.trim().isNotEmpty) 'phone': phone.trim(),
      'email': email,
      'password': password,
      if (role != null && role.isNotEmpty) 'role': role,
    });
  }

  @override
  Future<void> verifyOtp({
    required String email,
    required String otpCode,
  }) async {
    await _post('/auth/verify-otp', {
      'email': email,
      'otpCode': otpCode,
    });
  }

  @override
  Future<void> resendOtp({required String email}) async {
    await _post('/auth/resend-otp', {'email': email});
  }

  @override
  Future<AuthSession> login({
    required String identifier,
    required String password,
  }) async {
    final data = await _post('/auth/login', {
      'identifier': identifier,
      'password': password,
    });
    return AuthSession(
      accessToken: data['accessToken'] as String,
      refreshToken: data['refreshToken'] as String,
      user: AuthUser.fromJson(data['user'] as Map<String, dynamic>),
    );
  }

  @override
  Future<AuthUser> me({required String accessToken}) async {
    final data = await _get('/auth/me', bearerToken: accessToken);
    return AuthUser.fromJson(data['user'] as Map<String, dynamic>);
  }

  @override
  Future<AuthSession> refresh({required String refreshToken}) async {
    final data = await _post('/auth/refresh', {'refreshToken': refreshToken});
    return AuthSession(
      accessToken: data['accessToken'] as String,
      refreshToken: data['refreshToken'] as String,
      user: AuthUser.fromJson(data['user'] as Map<String, dynamic>),
    );
  }

  @override
  Future<void> logout({
    required String accessToken,
    required String refreshToken,
  }) async {
    await _post(
      '/auth/logout',
      {'refreshToken': refreshToken},
      bearerToken: accessToken,
    );
  }

  @override
  Future<void> forgotPassword({required String email}) async {
    await _post('/auth/forgot-password', {'email': email});
  }

  @override
  Future<void> resetPassword({
    required String email,
    required String otpCode,
    required String newPassword,
  }) async {
    await _post('/auth/reset-password', {
      'email': email,
      'otpCode': otpCode,
      'newPassword': newPassword,
    });
  }

  Future<void> changePassword({
    required String accessToken,
    required String currentPassword,
    required String newPassword,
  }) async {
    await _post(
      '/auth/change-password',
      {
        'currentPassword': currentPassword,
        'newPassword': newPassword,
      },
      bearerToken: accessToken,
    );
  }
}
