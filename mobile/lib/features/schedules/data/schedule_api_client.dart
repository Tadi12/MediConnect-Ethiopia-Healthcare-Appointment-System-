import 'dart:convert';
import 'package:http/http.dart' as http;
import '../../../core/config/api_config.dart';

abstract class ScheduleGateway {
  Future<void> saveWeeklySchedule({
    required String accessToken,
    required String doctorId,
    required int dayOfWeek,
    required String startTime,
    required String endTime,
    required int slotDurationMin,
  });

  Future<bool> addScheduleException({
    required String accessToken,
    required String doctorId,
    required String exceptionDate,
    required bool isAvailable,
    String? reason,
  });
}

class ScheduleApiClient implements ScheduleGateway {
  ScheduleApiClient({http.Client? client, String? baseUrl})
      : _client = client ?? http.Client(),
        _baseUrl = baseUrl ?? ApiConfig.baseUrl;

  final http.Client _client;
  final String _baseUrl;

  @override
  Future<void> saveWeeklySchedule({
    required String accessToken,
    required String doctorId,
    required int dayOfWeek,
    required String startTime,
    required String endTime,
    required int slotDurationMin,
  }) async {
    final res = await _client.put(
      Uri.parse('$_baseUrl/doctors/$doctorId/schedules'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $accessToken',
      },
      body: jsonEncode({
        'dayOfWeek': dayOfWeek,
        'startTime': startTime,
        'endTime': endTime,
        'slotDurationMin': slotDurationMin,
      }),
    );
    if (res.statusCode < 200 || res.statusCode >= 300) {
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      throw Exception((data['error'] as String?) ?? 'Could not save schedule.');
    }
  }

  @override
  Future<bool> addScheduleException({
    required String accessToken,
    required String doctorId,
    required String exceptionDate,
    required bool isAvailable,
    String? reason,
  }) async {
    final res = await _client.post(
      Uri.parse('$_baseUrl/doctors/$doctorId/exceptions'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $accessToken',
      },
      body: jsonEncode({
        'exceptionDate': exceptionDate,
        'isAvailable': isAvailable,
        if (reason != null && reason.isNotEmpty) 'reason': reason,
      }),
    );
    if (res.statusCode < 200 || res.statusCode >= 300) {
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      throw Exception((data['error'] as String?) ?? 'Could not save exception.');
    }
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    return (data['requiresBulkTriage'] as bool?) ?? false;
  }
}
