import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:sentry_flutter/sentry_flutter.dart';

const _envDsn = String.fromEnvironment('SENTRY_DSN');
const _defaultFlutterDsn =
    'https://96073e931228d231ea4fb780bbd68a8c@o4512622380974080.ingest.us.sentry.io/4512622588788736';
const _envEnvironment = String.fromEnvironment('SENTRY_ENVIRONMENT');

/// Crash/error reporting via Sentry (FR-050).
///
/// Uses `--dart-define=SENTRY_DSN=...` when provided, or falls back to the
/// configured `mediconnect-mobile` Sentry project DSN.
///
/// Only uncaught framework/platform errors are reported here. Expected,
/// user-facing failures (validation, offline, auth) stay in the UI layer
/// and are never sent to Sentry.
class ErrorTrackingService {
  ErrorTrackingService({
    String? dsn,
    String? environment,
    this.tracesSampleRate = 0,
  }) : dsn = dsn ?? (_envDsn.isNotEmpty ? _envDsn : _defaultFlutterDsn),
       _environment =
           environment ??
           (_envEnvironment.isNotEmpty
               ? _envEnvironment
               : (kReleaseMode ? 'production' : 'development'));

  final String dsn;
  final String _environment;

  /// Performance tracing sample rate (0 = errors only, the default).
  final double tracesSampleRate;

  bool get isConfigured => dsn.trim().isNotEmpty;

  /// Runs [appRunner] under Sentry when configured; otherwise runs it
  /// directly.
  Future<void> run(FutureOr<void> Function() appRunner) async {
    if (!isConfigured) {
      await appRunner();
      return;
    }
    await SentryFlutter.init((options) {
      options.dsn = dsn;
      options.environment = _environment;
      options.tracesSampleRate = tracesSampleRate;
    }, appRunner: appRunner);
  }

  void captureFlutterError(FlutterErrorDetails details) {
    if (!isConfigured) return;
    Sentry.captureException(details.exception, stackTrace: details.stack);
  }

  void captureError(Object error, [StackTrace? stackTrace]) {
    if (!isConfigured) return;
    Sentry.captureException(error, stackTrace: stackTrace);
  }
}
