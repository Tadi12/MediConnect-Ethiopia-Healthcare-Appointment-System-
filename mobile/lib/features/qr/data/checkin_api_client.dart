import 'dart:convert';
import 'package:http/http.dart' as http;
import '../../../core/config/api_config.dart';

class CheckInApiException implements Exception {
  const CheckInApiException({required this.message, this.code});

  final String message;
  final String? code;

  @override
  String toString() => message;
}

CheckInApiException _apiException(String body, String fallback) {
  try {
    final data = jsonDecode(body) as Map<String, dynamic>;
    return CheckInApiException(
      message: (data['error'] as String?) ?? fallback,
      code: data['code'] as String?,
    );
  } catch (_) {
    return CheckInApiException(message: fallback);
  }
}

abstract class CheckInGateway {
  Future<Map<String, dynamic>> verifyQr({
    required String accessToken,
    required Map<String, dynamic> payload,
  });

  Future<Map<String, dynamic>> verifyReference({
    required String accessToken,
    required String referenceCode,
  });

  Future<void> checkIn({
    required String accessToken,
    required String appointmentId,
    required String method,
  });

  Future<List<Map<String, dynamic>>> getDailyQueue({
    required String accessToken,
    required String facilityId,
    required String dateYmd,
  });
}

class CheckInApiClient implements CheckInGateway {
  CheckInApiClient({http.Client? client, String? baseUrl})
      : _client = client ?? http.Client(),
        _baseUrl = baseUrl ?? ApiConfig.baseUrl;

  final http.Client _client;
  final String _baseUrl;

  @override
  Future<Map<String, dynamic>> verifyQr({
    required String accessToken,
    required Map<String, dynamic> payload,
  }) async {
    final res = await _client.post(
      Uri.parse('$_baseUrl/qr/verify'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $accessToken',
      },
      body: jsonEncode(payload),
    );
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw CheckInApiException(
        message: (data['error'] as String?) ?? 'QR could not be verified.',
        code: data['code'] as String?,
      );
    }
    return data;
  }

  @override
  Future<Map<String, dynamic>> verifyReference({
    required String accessToken,
    required String referenceCode,
  }) async {
    final res = await _client.post(
      Uri.parse('$_baseUrl/reception/appointments/verify/reference'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $accessToken',
      },
      body: jsonEncode({'referenceCode': referenceCode.trim()}),
    );
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw CheckInApiException(
        message: (data['error'] as String?) ?? 'Reference could not be verified.',
        code: data['code'] as String?,
      );
    }
    return data;
  }

  @override
  Future<void> checkIn({
    required String accessToken,
    required String appointmentId,
    required String method,
  }) async {
    final res = await _client.post(
      Uri.parse('$_baseUrl/check-ins'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $accessToken',
      },
      body: jsonEncode({
        'appointmentId': appointmentId,
        'method': method,
      }),
    );
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw _apiException(res.body, 'Check-in could not be completed.');
    }
  }

  @override
  Future<List<Map<String, dynamic>>> getDailyQueue({
    required String accessToken,
    required String facilityId,
    required String dateYmd,
  }) async {
    final uri = Uri.parse('$_baseUrl/check-ins/queue').replace(
      queryParameters: {
        'facilityId': facilityId,
        'date': dateYmd,
      },
    );
    final res = await _client.get(
      uri,
      headers: {'Authorization': 'Bearer $accessToken'},
    );
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw CheckInApiException(
        message: (data['error'] as String?) ?? 'Could not load daily queue.',
        code: data['code'] as String?,
      );
    }
    final raw = (data['items'] as List<dynamic>?) ?? const [];
    return raw.whereType<Map<String, dynamic>>().toList();
  }
}
