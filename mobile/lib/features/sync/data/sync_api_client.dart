import 'dart:convert';
import 'package:http/http.dart' as http;
import '../../../core/config/api_config.dart';
import '../../booking/domain/booking_models.dart';
import 'local_cache_store.dart';

class SyncPushResultItem {
  const SyncPushResultItem({
    required this.id,
    required this.status,
    this.reason,
  });

  final String id;
  final String status; // APPLIED | ALREADY_APPLIED | CONFLICT | FAILED
  final String? reason;

  factory SyncPushResultItem.fromJson(Map<String, dynamic> json) {
    return SyncPushResultItem(
      id: json['id'] as String,
      status: json['status'] as String,
      reason: json['reason'] as String?,
    );
  }
}

class SyncPullResponse {
  const SyncPullResponse({
    required this.appointments,
    required this.serverTimeUtc,
  });

  final List<AppointmentItem> appointments;
  final String serverTimeUtc;
}

abstract class SyncGateway {
  Future<List<SyncPushResultItem>> pushQueue({
    required String accessToken,
    required List<QueuedSyncItem> items,
  });

  Future<SyncPullResponse> pullDelta({
    required String accessToken,
    String? sinceUtc,
  });
}

class SyncApiClient implements SyncGateway {
  SyncApiClient({http.Client? client, String? baseUrl})
      : _client = client ?? http.Client(),
        _baseUrl = baseUrl ?? ApiConfig.baseUrl;

  final http.Client _client;
  final String _baseUrl;

  @override
  Future<List<SyncPushResultItem>> pushQueue({
    required String accessToken,
    required List<QueuedSyncItem> items,
  }) async {
    final res = await _client.post(
      Uri.parse('$_baseUrl/sync/push'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $accessToken',
      },
      body: jsonEncode({
        'items': items
            .map((i) => {
                  'id': i.id,
                  'actionType': i.actionType,
                  'payload': jsonDecode(i.payloadJson) as Map<String, dynamic>,
                })
            .toList(),
      }),
    );
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('Sync push could not complete.');
    }
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    final results = (data['results'] as List<dynamic>? ?? [])
        .cast<Map<String, dynamic>>();
    return results.map(SyncPushResultItem.fromJson).toList();
  }

  @override
  Future<SyncPullResponse> pullDelta({
    required String accessToken,
    String? sinceUtc,
  }) async {
    final uri = Uri.parse('$_baseUrl/sync/pull').replace(
      queryParameters: {
        'since': ?sinceUtc,
      },
    );
    final res = await _client.get(
      uri,
      headers: {'Authorization': 'Bearer $accessToken'},
    );
    if (res.statusCode != 200) {
      throw Exception('Sync pull could not complete.');
    }
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    final appts = (data['appointments'] as List<dynamic>? ?? [])
        .cast<Map<String, dynamic>>()
        .map(AppointmentItem.fromJson)
        .toList();
    return SyncPullResponse(
      appointments: appts,
      serverTimeUtc: data['serverTimeUtc'] as String,
    );
  }
}
