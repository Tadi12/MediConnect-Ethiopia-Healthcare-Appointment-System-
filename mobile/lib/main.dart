import 'dart:async';
import 'dart:io';
import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/foundation.dart' show kReleaseMode;
import 'package:flutter_bloc/flutter_bloc.dart';

import 'core/l10n/app_strings.dart';
import 'core/services/app_services.dart';
import 'core/services/app_update_service.dart';
import 'core/services/error_tracking_service.dart';
import 'core/services/location_service.dart';
import 'core/services/payment_deep_link_service.dart';
import 'core/services/push_notification_service.dart';
import 'core/services/status_bar_notifier.dart';
import 'core/services/voice_input_service.dart';
import 'core/services/voice_output_service.dart';
import 'core/storage/app_settings_storage.dart';
import 'core/storage/secure_token_storage.dart';
import 'core/widgets/app_update_dialog.dart';
import 'design/theme.dart';
import 'design/tokens.dart';
import 'features/auth/data/auth_api_client.dart';
import 'features/auth/presentation/auth_bloc.dart';
import 'features/auth/presentation/forgot_password_screen.dart';
import 'features/auth/presentation/home_shell_screen.dart';
import 'features/auth/presentation/login_screen.dart';
import 'features/auth/presentation/otp_verify_screen.dart';
import 'features/auth/presentation/register_screen.dart';
import 'features/auth/presentation/splash_screen.dart';
import 'features/auth/presentation/welcome_screen.dart';
import 'features/facility_registration/data/facility_application_api_client.dart';
import 'features/notifications/data/notification_api_client.dart';
import 'features/notifications/presentation/notifications_screen.dart';
import 'features/auth/presentation/applicant_registration_screen.dart';
import 'features/booking/data/booking_api_client.dart';
import 'features/booking/presentation/payment_result_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final errorTracking = ErrorTrackingService();

  // Centralized framework error handling: preserve the default console
  // reporting (chain the previous handler, or present the error), add a
  // log line, forward to Sentry when configured, and never surface raw
  // framework errors to users in release.
  final previousOnError = FlutterError.onError;
  FlutterError.onError = (details) {
    errorTracking.captureFlutterError(details);
    if (previousOnError != null) {
      previousOnError(details);
    } else {
      FlutterError.presentError(details);
    }
    debugPrint('[MediConnect] Flutter error: ${details.exception}');
  };
  PlatformDispatcher.instance.onError = (error, stackTrace) {
    debugPrint('[MediConnect] Unhandled error: $error\n$stackTrace');
    errorTracking.captureError(error, stackTrace);
    // Mark handled so a stray async/platform error cannot kill the isolate
    // and take unrelated screens down with it. The full error and stack
    // trace are logged above for diagnosis; nothing is swallowed silently
    // and no operation reports success on failure.
    return true;
  };

  await errorTracking.run(_runApp);
}

void _runApp() {
  if (kReleaseMode) {
    ErrorWidget.builder = (details) => const _FriendlyErrorWidget();
  }

  runApp(const MediConnectApp());
}

/// Release-mode replacement for the red error screen: a calm, themed
/// message with no stack traces or raw exception text. Debug builds keep
/// the default red screen so defects stay visible during development.
class _FriendlyErrorWidget extends StatelessWidget {
  const _FriendlyErrorWidget();

  @override
  Widget build(BuildContext context) {
    try {
      final theme = Theme.of(context);
      return Container(
        color: theme.colorScheme.errorContainer,
        alignment: Alignment.center,
        padding: const EdgeInsets.all(24),
        child: Text(
          'Something went wrong in MediConnect.\nPlease restart the app.',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onErrorContainer,
          ),
        ),
      );
    } catch (_) {
      return const SizedBox.shrink();
    }
  }
}

class MediConnectApp extends StatelessWidget {
  const MediConnectApp({
    super.key,
    this.authGateway,
    this.tokenStorage,
    this.facilityApplicationGateway,
    this.pushService,
    this.paymentDeepLinks,
    this.appUpdateService,
    this.showSplash = true,
  });

  final AuthGateway? authGateway;
  final TokenStorage? tokenStorage;
  final FacilityApplicationGateway? facilityApplicationGateway;
  final PushNotificationService? pushService;
  final PaymentDeepLinkSource? paymentDeepLinks;
  final AppUpdateService? appUpdateService;
  final bool showSplash;

  @override
  Widget build(BuildContext context) {
    return AppServices(
      voiceInput: SpeechToTextVoiceInputService(),
      location: GeolocatorLocationService(),
      voiceOutput: FlutterTtsVoiceOutputService(),
      child: MultiBlocProvider(
        providers: [
          BlocProvider(
            create: (_) => AppSettingsCubit(
              storage: SharedPreferencesAppSettingsStorage(),
            ),
          ),
          BlocProvider(
            create: (_) => AuthBloc(
              api: authGateway ?? AuthApiClient(),
              tokenStorage: tokenStorage ?? SecureTokenStorage(),
              tokenRefreshInterval: const Duration(minutes: 10),
            ),
          ),
        ],
        child: BlocBuilder<AppSettingsCubit, AppSettingsState>(
          builder: (context, settings) {
            return MaterialApp(
              title: 'MediConnect Ethiopia',
              debugShowCheckedModeBanner: false,
              theme: AppTheme.withAccessibility(
                settings.contrastMode == ContrastMode.highContrastLight
                    ? AppTheme.highContrastLight
                    : settings.contrastMode == ContrastMode.highContrastDark
                    ? AppTheme.highContrastDark
                    : AppTheme.light,
                largeTouchTargets: settings.largeTouchTargets,
                reduceAnimations: settings.reduceAnimations,
              ),
              darkTheme: AppTheme.withAccessibility(
                settings.contrastMode == ContrastMode.highContrastLight
                    ? AppTheme.highContrastLight
                    : settings.contrastMode == ContrastMode.highContrastDark
                    ? AppTheme.highContrastDark
                    : AppTheme.dark,
                largeTouchTargets: settings.largeTouchTargets,
                reduceAnimations: settings.reduceAnimations,
              ),
              themeMode: settings.contrastMode == ContrastMode.highContrastLight
                  ? ThemeMode.light
                  : settings.contrastMode == ContrastMode.highContrastDark
                  ? ThemeMode.dark
                  : settings.themeMode,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  textScaler: TextScaler.linear(settings.textScale),
                  disableAnimations: settings.reduceAnimations,
                ),
                child: child ?? const SizedBox.shrink(),
              ),
              home: _AuthGate(
                facilityApplicationGateway: facilityApplicationGateway,
                pushService: pushService,
                paymentDeepLinks: paymentDeepLinks,
                appUpdateService: appUpdateService,
                showSplash: showSplash,
              ),
            );
          },
        ),
      ),
    );
  }
}

class _AuthGate extends StatefulWidget {
  const _AuthGate({
    this.facilityApplicationGateway,
    this.pushService,
    this.paymentDeepLinks,
    this.appUpdateService,
    this.showSplash = true,
  });

  final FacilityApplicationGateway? facilityApplicationGateway;
  final PushNotificationService? pushService;
  final PaymentDeepLinkSource? paymentDeepLinks;
  final AppUpdateService? appUpdateService;
  final bool showSplash;

  @override
  State<_AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<_AuthGate> with WidgetsBindingObserver {
  late bool _showSplash = widget.showSplash;
  bool _showWelcome = true;
  bool _showRegister = false;
  bool _showForgotPassword = false;
  bool _showApplicantRegistration = false;

  late final PushNotificationService _pushService;
  late final bool _ownsPushService;
  late final PaymentDeepLinkSource _paymentDeepLinks;
  late final AppUpdateService _appUpdateService;
  bool _checkingUpdate = false;
  bool _updateDialogOpen = false;
  String? _dismissedUpdateKey;
  StreamSubscription<Uri>? _paymentDeepLinkSub;
  PaymentDeepLink? _pendingPaymentLink;
  String? _lastOpenedPaymentKey;
  bool _openingPaymentResult = false;
  String? _lastAccessToken;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _appUpdateService = widget.appUpdateService ?? AppUpdateService();
    _ownsPushService = widget.pushService == null;
    _pushService =
        widget.pushService ??
        PushNotificationService(
          registrar: NotificationApiClient(),
          statusBarNotifier: LocalStatusBarNotifier(),
        );
    _pushService.onForegroundMessage = (message) {
      if (!mounted) return;
      final title = message.title ?? '';
      final body = message.body ?? '';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(body.isEmpty ? title : '$title\n$body'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    };
    _pushService.onMessageTap = (_) => _openNotifications();
    _paymentDeepLinks =
        widget.paymentDeepLinks ?? AppLinksPaymentDeepLinkSource();
    unawaited(_initPaymentDeepLinks());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<AuthBloc>().add(const AuthSessionRestoreRequested());
        if (!_showSplash) {
          unawaited(_checkForUpdate());
        }
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_checkForUpdate());
    }
  }

  Future<void> _checkForUpdate() async {
    if (_checkingUpdate || _updateDialogOpen || !mounted) return;
    _checkingUpdate = true;
    AppUpdateInfo? update;
    try {
      update = await _appUpdateService.checkForUpdate();
    } finally {
      _checkingUpdate = false;
    }
    final pending = update;
    if (!mounted || pending == null) return;
    if (!pending.force && _dismissedUpdateKey == pending.key) return;
    _updateDialogOpen = true;
    try {
      await showDialog<void>(
        context: context,
        barrierDismissible: !pending.force,
        builder: (_) => AppUpdateDialog(update: pending),
      );
    } finally {
      _updateDialogOpen = false;
    }
    if (!pending.force) {
      _dismissedUpdateKey = pending.key;
    }
  }

  Future<void> _initPaymentDeepLinks() async {
    try {
      final initial = await _paymentDeepLinks.getInitialLink();
      if (initial != null && mounted) {
        _onPaymentDeepLink(initial);
      }
    } catch (_) {
      // Deep link lookup failure is non-fatal.
    }
    _paymentDeepLinkSub = _paymentDeepLinks.uriLinkStream.listen(
      (uri) {
        if (mounted) _onPaymentDeepLink(uri);
      },
      onError: (_) {
        // Ignore malformed platform link events.
      },
    );
  }

  void _onPaymentDeepLink(Uri uri) {
    final link = parsePaymentDeepLink(uri);
    if (link == null) return;
    _pendingPaymentLink = link;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _tryOpenPaymentResult();
    });
  }

  void _tryOpenPaymentResult() {
    if (!mounted || _openingPaymentResult) return;
    final link = _pendingPaymentLink;
    if (link == null) return;
    final token = _lastAccessToken;
    if (token == null) return;
    final key = link.txRef != null
        ? 'tx:${link.txRef}'
        : 'uri:${link.uri.toString()}';
    _pendingPaymentLink = null;
    if (key == _lastOpenedPaymentKey) return;
    _lastOpenedPaymentKey = key;
    _openingPaymentResult = true;
    unawaited(_openPaymentResult(token, link));
  }

  Future<void> _openPaymentResult(
    String accessToken,
    PaymentDeepLink link,
  ) async {
    try {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => PaymentResultScreen(
            accessToken: accessToken,
            txRef: link.txRef ?? '',
            linkError: link.errorMessage,
            bookingApi: BookingApiClient(),
          ),
        ),
      );
    } finally {
      _openingPaymentResult = false;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_paymentDeepLinkSub?.cancel());
    if (_ownsPushService) {
      unawaited(_pushService.dispose());
    }
    super.dispose();
  }

  void _openNotifications() {
    final accessToken = _lastAccessToken;
    if (!mounted || accessToken == null) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => NotificationsScreen(
          accessToken: accessToken,
          api: NotificationApiClient(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<AuthBloc, AuthState>(
      listenWhen: (previous, current) =>
          previous.runtimeType != current.runtimeType ||
          (current is AuthAuthenticated &&
              (previous is! AuthAuthenticated ||
                  previous.session.accessToken != current.session.accessToken)),
      listener: (context, state) {
        if (state is AuthAuthenticated) {
          _lastAccessToken = state.session.accessToken;
          unawaited(_pushService.registerForSession(state.session.accessToken));
          if (_pushService.consumePendingTap() != null) {
            _openNotifications();
          }
          WidgetsBinding.instance.addPostFrameCallback((_) {
            _tryOpenPaymentResult();
          });
        } else if (state is AuthUnauthenticated) {
          if (_lastAccessToken != null) {
            final accessToken = _lastAccessToken!;
            _lastAccessToken = null;
            unawaited(_pushService.clearForSession(accessToken));
          }
          if (state.isSuccess &&
              (_showRegister ||
                  _showApplicantRegistration ||
                  _showForgotPassword ||
                  _showWelcome)) {
            setState(() {
              _showRegister = false;
              _showApplicantRegistration = false;
              _showForgotPassword = false;
              _showWelcome = false;
            });
          }
        }
      },
      child: AnimatedSwitcher(
        duration: AppMotion.medium,
        switchInCurve: AppMotion.ease,
        switchOutCurve: AppMotion.ease,
        child: _showSplash
            ? MediConnectSplashScreen(
                key: const ValueKey('mediconnect-splash'),
                onComplete: () {
                  if (mounted) {
                    setState(() => _showSplash = false);
                    unawaited(_checkForUpdate());
                  }
                },
              )
            : BlocBuilder<AuthBloc, AuthState>(
                key: const ValueKey('mediconnect-auth-gate'),
                builder: (context, state) {
                  if (state is AuthAuthenticated) {
                    return HomeShellScreen(
                      session: state.session,
                      facilityApplicationGateway:
                          widget.facilityApplicationGateway,
                    );
                  }
                  if (state is AuthOtpPending) {
                    return OtpVerifyScreen(
                      email: state.email,
                      feedback: state.feedback,
                    );
                  }
                  if (_showForgotPassword) {
                    return ForgotPasswordScreen(
                      api: context.read<AuthBloc>().api,
                      onDone: () => setState(() => _showForgotPassword = false),
                    );
                  }
                  if (_showApplicantRegistration) {
                    return ApplicantRegistrationScreen(
                      onBackToLogin: () =>
                          setState(() => _showApplicantRegistration = false),
                    );
                  }
                  if (_showRegister) {
                    return RegisterScreen(
                      onBackToLogin: () =>
                          setState(() => _showRegister = false),
                    );
                  }
                  if (_showWelcome) {
                    return PopScope(
                      canPop: false,
                      onPopInvokedWithResult: (didPop, result) {
                        if (!didPop && Platform.isAndroid) {
                          SystemNavigator.pop();
                        }
                      },
                      child: WelcomeScreen(
                        onGetStarted: () => setState(() {
                          _showWelcome = false;
                          _showRegister = true;
                        }),
                        onLogin: () => setState(() {
                          _showWelcome = false;
                        }),
                        onRegisterFacility: () => setState(() {
                          _showWelcome = false;
                          _showApplicantRegistration = true;
                        }),
                      ),
                    );
                  }
                  return LoginScreen(
                    onCreateAccount: () => setState(() => _showRegister = true),
                    onForgotPassword: () =>
                        setState(() => _showForgotPassword = true),
                    onRegisterFacility: () =>
                        setState(() => _showApplicantRegistration = true),
                    onBack: () => setState(() => _showWelcome = true),
                  );
                },
              ),
      ),
    );
  }
}
