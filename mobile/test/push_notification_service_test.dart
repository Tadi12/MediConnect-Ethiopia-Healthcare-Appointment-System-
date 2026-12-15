import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mediconnect_mobile/core/services/push_notification_service.dart';
import 'package:mediconnect_mobile/features/notifications/data/notification_api_client.dart';

class FakeRegistrar implements DeviceTokenRegistrar {
  final List<({String accessToken, String deviceToken})> registered = [];
  final List<String> cleared = [];
  bool throwOnRegister = false;

  @override
  Future<void> registerDeviceToken({
    required String accessToken,
    required String deviceToken,
  }) async {
    if (throwOnRegister) throw Exception('backend down');
    registered.add((accessToken: accessToken, deviceToken: deviceToken));
  }

  @override
  Future<void> clearDeviceToken({required String accessToken}) async {
    cleared.add(accessToken);
  }
}

class FakePushMessaging implements PushMessaging {
  final StreamController<String> registeredController =
      StreamController<String>.broadcast();
  final StreamController<PushMessage> messageController =
      StreamController<PushMessage>.broadcast();
  final StreamController<PushMessage> openedController =
      StreamController<PushMessage>.broadcast();

  String tokenToEmit = 'fcm-token-1';
  PushMessage? initialMessage;
  bool permissionRequested = false;
  bool registered = false;

  @override
  Future<void> requestPermission() async {
    permissionRequested = true;
  }

  @override
  Future<void> register() async {
    registered = true;
    registeredController.add(tokenToEmit);
  }

  @override
  Future<PushMessage?> getInitialMessage() async => initialMessage;

  @override
  Stream<String> get onRegistered => registeredController.stream;

  @override
  Stream<PushMessage> get onMessage => messageController.stream;

  @override
  Stream<PushMessage> get onMessageOpenedApp => openedController.stream;
}

PushNotificationService buildService(
  FakeRegistrar registrar,
  FakePushMessaging messaging, {
  bool failInit = false,
}) {
  return PushNotificationService(
    registrar: registrar,
    initializer: () async {
      if (failInit) throw Exception('no firebase config');
    },
    messagingProvider: () => messaging,
  );
}

Future<void> pumpEventQueue() => Future<void>.delayed(Duration.zero);

void main() {
  group('PushNotificationService', () {
    test('registers the FCM token for the signed-in session', () async {
      final registrar = FakeRegistrar();
      final messaging = FakePushMessaging();
      final service = buildService(registrar, messaging);

      await service.registerForSession('access-1');

      expect(service.isEnabled, isTrue);
      expect(messaging.permissionRequested, isTrue);
      expect(registrar.registered, [
        (accessToken: 'access-1', deviceToken: 'fcm-token-1'),
      ]);
    });

    test('re-registers when the token rotates', () async {
      final registrar = FakeRegistrar();
      final messaging = FakePushMessaging();
      final service = buildService(registrar, messaging);
      await service.registerForSession('access-1');

      messaging.registeredController.add('fcm-token-2');
      await pumpEventQueue();
      await pumpEventQueue();

      expect(registrar.registered.last.deviceToken, 'fcm-token-2');
      expect(registrar.registered.last.accessToken, 'access-1');
    });

    test('clears the backend token once on sign-out', () async {
      final registrar = FakeRegistrar();
      final messaging = FakePushMessaging();
      final service = buildService(registrar, messaging);
      await service.registerForSession('access-1');

      await service.clearForSession('access-1');
      await service.clearForSession('access-1');

      expect(registrar.cleared, ['access-1']);
    });

    test('stays disabled and silent when Firebase is not configured', () async {
      final registrar = FakeRegistrar();
      final messaging = FakePushMessaging();
      final service = buildService(registrar, messaging, failInit: true);

      await service.registerForSession('access-1');

      expect(service.isEnabled, isFalse);
      expect(registrar.registered, isEmpty);
    });

    test('swallows backend registration failures', () async {
      final registrar = FakeRegistrar()..throwOnRegister = true;
      final messaging = FakePushMessaging();
      final service = buildService(registrar, messaging);

      await service.registerForSession('access-1');

      expect(service.isEnabled, isTrue);
      expect(registrar.registered, isEmpty);
    });

    test('forwards foreground and tapped messages to callbacks', () async {
      final registrar = FakeRegistrar();
      final messaging = FakePushMessaging();
      final service = buildService(registrar, messaging);
      final foreground = <PushMessage>[];
      final tapped = <PushMessage>[];
      service.onForegroundMessage = foreground.add;
      service.onMessageTap = tapped.add;

      await service.initialize();
      messaging.messageController.add(
        const PushMessage(title: 'Confirmed', body: 'See you tomorrow'),
      );
      messaging.openedController.add(
        const PushMessage(title: 'Reminder', body: 'In 2 hours'),
      );
      await pumpEventQueue();
      await pumpEventQueue();

      expect(foreground.single.title, 'Confirmed');
      expect(tapped.single.body, 'In 2 hours');
    });

    test('buffers a terminated-state tap until a callback exists', () async {
      final registrar = FakeRegistrar();
      final messaging = FakePushMessaging()
        ..initialMessage = const PushMessage(title: 'Confirmed');
      final service = buildService(registrar, messaging);

      await service.initialize();

      expect(service.consumePendingTap()?.title, 'Confirmed');
      expect(service.consumePendingTap(), isNull);
    });
  });
}
