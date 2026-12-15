import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mediconnect_mobile/core/services/error_tracking_service.dart';

void main() {
  group('ErrorTrackingService', () {
    test('is disabled without a DSN and run() executes the runner', () async {
      final service = ErrorTrackingService(dsn: '');
      var ran = false;

      await service.run(() {
        ran = true;
      });

      expect(service.isConfigured, isFalse);
      expect(ran, isTrue);
    });

    test('treats a whitespace-only DSN as unconfigured', () {
      expect(ErrorTrackingService(dsn: '   ').isConfigured, isFalse);
    });

    test('is configured when a DSN is supplied', () {
      final service = ErrorTrackingService(dsn: 'https://public@example.com/1');
      expect(service.isConfigured, isTrue);
    });

    test('run() propagates runner errors when unconfigured', () async {
      final service = ErrorTrackingService(dsn: '');

      await expectLater(
        service.run(() => throw StateError('boom')),
        throwsStateError,
      );
    });

    test('capture methods are no-ops when unconfigured', () {
      final service = ErrorTrackingService(dsn: '');

      expect(
        () => service.captureError(Exception('x'), StackTrace.empty),
        returnsNormally,
      );
      expect(
        () => service.captureFlutterError(
          FlutterErrorDetails(exception: Exception('x')),
        ),
        returnsNormally,
      );
    });
  });
}
