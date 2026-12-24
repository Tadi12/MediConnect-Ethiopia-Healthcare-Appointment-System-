import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import '../../features/notifications/data/notification_api_client.dart';
import 'status_bar_notifier.dart';

/// A push message normalized away from the Firebase types so the service
/// (and its tests) do not depend on platform channels.
class PushMessage {
  const PushMessage({this.title, this.body, this.data = const {}});

  final String? title;
  final String? body;
  final Map<String, String> data;
}

/// The slice of FirebaseMessaging the service needs.
abstract class PushMessaging {
  Future<void> requestPermission();

  /// Returns the default FCM token for this device.
  Future<String?> getToken();
  Future<PushMessage?> getInitialMessage();
  Stream<String> get onTokenRefresh;
  Stream<PushMessage> get onMessage;
  Stream<PushMessage> get onMessageOpenedApp;
}

PushMessage _fromRemoteMessage(RemoteMessage message) {
  return PushMessage(
    title: message.notification?.title,
    body: message.notification?.body,
    data: message.data.map((key, value) => MapEntry(key, value.toString())),
  );
}

class FirebasePushMessaging implements PushMessaging {
  FirebasePushMessaging(this._messaging);

  final FirebaseMessaging _messaging;

  @override
  Future<void> requestPermission() async {
    await _messaging.requestPermission();
  }

  @override
  // ignore: deprecated_member_use
  Future<String?> getToken() => _messaging.getToken();

  @override
  Future<PushMessage?> getInitialMessage() async {
    final message = await _messaging.getInitialMessage();
    return message == null ? null : _fromRemoteMessage(message);
  }

  @override
  // ignore: deprecated_member_use
  Stream<String> get onTokenRefresh => _messaging.onTokenRefresh;

  @override
  Stream<PushMessage> get onMessage =>
      FirebaseMessaging.onMessage.map(_fromRemoteMessage);

  @override
  Stream<PushMessage> get onMessageOpenedApp =>
      FirebaseMessaging.onMessageOpenedApp.map(_fromRemoteMessage);
}

/// Required top-level background handler. Notification payloads are
/// displayed by the OS while the app is backgrounded/terminated; this only
/// keeps the isolate alive long enough to initialize Firebase.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  try {
    await Firebase.initializeApp();
  } catch (_) {
    // No Firebase configuration on this build; nothing to process.
  }
}

/// Owns FCM initialization and device-token registration (FR-049).
///
/// Everything is best-effort by design: when Firebase is not configured
/// (no `google-services.json` / `GoogleService-Info.plist` yet) or the user
/// declines permission, the in-app notification inbox keeps working and
/// only real push delivery is unavailable. No method throws.
class PushNotificationService {
  PushNotificationService({
    required this.registrar,
    Future<void> Function()? initializer,
    PushMessaging? Function()? messagingProvider,
    this.statusBarNotifier,
  }) : _initializer = initializer ?? _defaultInitialize,
       _messagingProvider = messagingProvider ?? _defaultMessaging;

  final DeviceTokenRegistrar registrar;
  final Future<void> Function() _initializer;
  final PushMessaging? Function() _messagingProvider;

  /// Shows foreground pushes in the phone status bar.
  final StatusBarNotifier? statusBarNotifier;

  static Future<void> _defaultInitialize() async {
    await Firebase.initializeApp();
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
    await FirebaseMessaging.instance
        .setForegroundNotificationPresentationOptions(
          alert: true,
          badge: true,
          sound: true,
        );
  }

  static PushMessaging? _defaultMessaging() {
    try {
      return FirebasePushMessaging(FirebaseMessaging.instance);
    } catch (_) {
      return null;
    }
  }

  /// Invoked for pushes received while the app is in the foreground
  /// (the OS does not display a banner automatically in that state).
  void Function(PushMessage message)? onForegroundMessage;

  /// Invoked when the user taps a push (background or terminated state).
  void Function(PushMessage message)? onMessageTap;

  bool _initialized = false;
  PushMessaging? _messaging;
  String? _accessToken;
  String? _currentToken;
  String? _registeredToken;
  String? _registerInFlightToken;
  Future<void>? _registerInFlight;
  PushMessage? _pendingTap;
  final List<StreamSubscription<dynamic>> _subscriptions = [];

  bool get isEnabled => _initialized;

  /// A tap that terminated-launched the app, delivered before any tap
  /// callback was assigned. Consumed once.
  PushMessage? consumePendingTap() {
    final pending = _pendingTap;
    _pendingTap = null;
    return pending;
  }

  Future<bool> initialize() async {
    if (_initialized) return true;
    try {
      await _initializer();
      final messaging = _messagingProvider();
      if (messaging == null) return false;
      await messaging.requestPermission();
      _messaging = messaging;
      _initialized = true;
      await statusBarNotifier?.initialize(onTap: _handleStatusBarTap);

      _subscriptions.add(
        // ignore: deprecated_member_use
        messaging.onTokenRefresh.listen((token) {
          _currentToken = token;
          if (_accessToken != null && token.isNotEmpty) {
            unawaited(_registerToken(token));
          }
        }),
      );

      // ignore: deprecated_member_use
      final initialToken = await messaging.getToken();
      if (initialToken != null && initialToken.isNotEmpty) {
        _currentToken = initialToken;
        if (_accessToken != null) {
          unawaited(_registerToken(initialToken));
        }
      }
      _subscriptions.add(
        messaging.onMessage.listen((message) {
          final title = (message.title ?? '').trim();
          final body = (message.body ?? '').trim();
          if (title.isNotEmpty || body.isNotEmpty) {
            unawaited(
              statusBarNotifier?.show(
                title: title.isEmpty ? 'MediConnect' : title,
                body: body,
              ),
            );
          }
          onForegroundMessage?.call(message);
        }),
      );
      _subscriptions.add(
        messaging.onMessageOpenedApp.listen((message) {
          final callback = onMessageTap;
          if (callback != null) {
            callback(message);
          } else {
            _pendingTap = message;
          }
        }),
      );

      final initial = await messaging.getInitialMessage();
      if (initial != null) {
        final callback = onMessageTap;
        if (callback != null) {
          callback(initial);
        } else {
          _pendingTap = initial;
        }
      }
      return true;
    } catch (error) {
      debugPrint('[Push] initialization unavailable: $error');
      _initialized = false;
      return false;
    }
  }

  void _handleStatusBarTap() {
    final callback = onMessageTap;
    if (callback != null) {
      callback(const PushMessage());
    } else {
      _pendingTap = const PushMessage();
    }
  }

  /// Call after sign-in/session-restore with the live access token.
  Future<void> registerForSession(String accessToken) async {
    _accessToken = accessToken;
    try {
      if (!_initialized && !await initialize()) return;
      final messaging = _messaging;
      if (messaging == null) return;
      var token = _currentToken;
      if (token == null || token.isEmpty) {
        // ignore: deprecated_member_use
        token = await messaging.getToken();
        _currentToken = token;
      }
      if (token == null || token.isEmpty) {
        try {
          // ignore: deprecated_member_use
          token = await messaging.onTokenRefresh.first.timeout(
            const Duration(seconds: 15),
          );
          _currentToken = token;
        } catch (_) {
          token = null;
        }
      }
      if (token == null || token.isEmpty) return;
      await _registerToken(token);
    } catch (error) {
      debugPrint('[Push] token registration unavailable: $error');
    }
  }

  /// Call on sign-out with the access token that is about to be dropped.
  Future<void> clearForSession(String accessToken) async {
    _accessToken = null;
    if (_registeredToken == null) return;
    try {
      await registrar.clearDeviceToken(accessToken: accessToken);
    } catch (error) {
      debugPrint('[Push] token clear failed: $error');
    } finally {
      _registeredToken = null;
    }
  }

  Future<void> _registerToken(String token) async {
    if (token == _registeredToken) return;
    final inFlight = _registerInFlight;
    if (inFlight != null && _registerInFlightToken == token) {
      await inFlight;
      return;
    }
    _registerInFlightToken = token;
    final future = _doRegisterToken(token);
    _registerInFlight = future;
    try {
      await future;
    } finally {
      if (_registerInFlightToken == token) {
        _registerInFlight = null;
        _registerInFlightToken = null;
      }
    }
  }

  Future<void> _doRegisterToken(String token) async {
    final accessToken = _accessToken;
    if (accessToken == null) return;
    try {
      await registrar.registerDeviceToken(
        accessToken: accessToken,
        deviceToken: token,
      );
      _registeredToken = token;
    } catch (error) {
      debugPrint('[Push] token registration failed: $error');
    }
  }

  Future<void> dispose() async {
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
    _subscriptions.clear();
  }
}
