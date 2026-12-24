import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// Shows app notifications in the phone status bar (system notification tray).
abstract class StatusBarNotifier {
  Future<void> initialize({void Function()? onTap});
  Future<void> show({required String title, required String body});
}

class LocalStatusBarNotifier implements StatusBarNotifier {
  LocalStatusBarNotifier({FlutterLocalNotificationsPlugin? plugin})
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;
  bool _initialized = false;
  int _nextId = 1000;

  static const _channelId = 'mediconnect_notifications';
  static const _channelName = 'MediConnect notifications';
  static const _channelDescription =
      'Appointment, queue and check-in alerts';

  @override
  Future<void> initialize({void Function()? onTap}) async {
    if (_initialized) return;
    try {
      if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
      await _plugin.initialize(
        const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        ),
        onDidReceiveNotificationResponse: (_) => onTap?.call(),
      );
      final androidPlugin = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      await androidPlugin?.createNotificationChannel(
        const AndroidNotificationChannel(
          _channelId,
          _channelName,
          description: _channelDescription,
          importance: Importance.high,
        ),
      );
      await androidPlugin?.requestNotificationsPermission();
      _initialized = true;
    } catch (error) {
      debugPrint('[StatusBar] unavailable: $error');
    }
  }

  @override
  Future<void> show({required String title, required String body}) async {
    if (!_initialized) return;
    try {
      await _plugin.show(
        _nextId++,
        title,
        body,
        const NotificationDetails(
          android: AndroidNotificationDetails(
            _channelId,
            _channelName,
            channelDescription: _channelDescription,
            importance: Importance.high,
            priority: Priority.high,
          ),
        ),
      );
    } catch (error) {
      debugPrint('[StatusBar] show failed: $error');
    }
  }
}
