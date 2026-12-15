import 'dart:convert';

import 'package:equatable/equatable.dart';
import 'package:http/http.dart' as http;

import '../../../core/config/api_config.dart';

class NotificationItem extends Equatable {
  const NotificationItem({
    required this.notificationId,
    required this.titleEn,
    required this.titleAm,
    required this.bodyEn,
    required this.bodyAm,
    required this.isRead,
    required this.createdAt,
  });

  final String notificationId;
  final String titleEn;
  final String titleAm;
  final String bodyEn;
  final String bodyAm;
  final bool isRead;
  final String createdAt;

  factory NotificationItem.fromJson(Map<String, dynamic> json) {
    return NotificationItem(
      notificationId: json['notificationId'] as String,
      titleEn: json['titleEn'] as String,
      titleAm: json['titleAm'] as String,
      bodyEn: json['bodyEn'] as String,
      bodyAm: json['bodyAm'] as String,
      isRead: (json['isRead'] as bool?) ?? false,
      createdAt: (json['createdAt'] as String?) ?? '',
    );
  }

  @override
  List<Object?> get props => [
    notificationId,
    titleEn,
    titleAm,
    bodyEn,
    bodyAm,
    isRead,
    createdAt,
  ];
}

abstract class NotificationGateway {
  Future<List<NotificationItem>> listNotifications({
    required String accessToken,
  });

  Future<void> markRead({
    required String accessToken,
    required String notificationId,
  });
}

/// Registers/clears this device's FCM token with the backend (FR-049).
/// Kept separate from [NotificationGateway] so push registration does not
/// widen the inbox contract every fake must implement.
abstract class DeviceTokenRegistrar {
  Future<void> registerDeviceToken({
    required String accessToken,
    required String deviceToken,
  });

  Future<void> clearDeviceToken({required String accessToken});
}

class NotificationApiClient
    implements NotificationGateway, DeviceTokenRegistrar {
  NotificationApiClient({http.Client? client, String? baseUrl})
    : _client = client ?? http.Client(),
      _baseUrl = baseUrl ?? ApiConfig.baseUrl;

  final http.Client _client;
  final String _baseUrl;

  @override
  Future<List<NotificationItem>> listNotifications({
    required String accessToken,
  }) async {
    final res = await _client.get(
      Uri.parse('$_baseUrl/notifications'),
      headers: {'Authorization': 'Bearer $accessToken'},
    );
    if (res.statusCode != 200) {
      throw Exception('Could not load notifications.');
    }
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    final items = (data['items'] as List<dynamic>? ?? [])
        .cast<Map<String, dynamic>>();
    return items.map(NotificationItem.fromJson).toList();
  }

  @override
  Future<void> markRead({
    required String accessToken,
    required String notificationId,
  }) async {
    await _client.patch(
      Uri.parse('$_baseUrl/notifications/$notificationId/read'),
      headers: {'Authorization': 'Bearer $accessToken'},
    );
  }

  @override
  Future<void> registerDeviceToken({
    required String accessToken,
    required String deviceToken,
  }) async {
    final res = await _client.post(
      Uri.parse('$_baseUrl/notifications/device-token'),
      headers: {
        'Authorization': 'Bearer $accessToken',
        'Content-Type': 'application/json',
      },
      body: jsonEncode({'deviceToken': deviceToken}),
    );
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('Could not register device token.');
    }
  }

  @override
  Future<void> clearDeviceToken({required String accessToken}) async {
    final res = await _client.delete(
      Uri.parse('$_baseUrl/notifications/device-token'),
      headers: {'Authorization': 'Bearer $accessToken'},
    );
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('Could not clear device token.');
    }
  }
}
