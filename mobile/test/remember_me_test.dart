import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mediconnect_mobile/core/l10n/app_strings.dart';
import 'package:mediconnect_mobile/core/storage/login_preferences.dart';
import 'package:mediconnect_mobile/core/storage/secure_token_storage.dart';
import 'package:mediconnect_mobile/design/stitch_widgets.dart';
import 'package:mediconnect_mobile/design/theme.dart';
import 'package:mediconnect_mobile/features/auth/data/auth_api_client.dart';
import 'package:mediconnect_mobile/features/auth/domain/auth_models.dart';
import 'package:mediconnect_mobile/features/auth/presentation/auth_bloc.dart';
import 'package:mediconnect_mobile/features/auth/presentation/login_screen.dart';
import 'package:mediconnect_mobile/features/notifications/data/notification_api_client.dart';
import 'package:mediconnect_mobile/features/notifications/presentation/notifications_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeLoginPreferences implements LoginPreferences {
  RememberedLogin? stored;
  int saves = 0;
  int clears = 0;

  @override
  Future<RememberedLogin?> load() async => stored;

  @override
  Future<void> save(RememberedLogin login) async {
    stored = login;
    saves++;
  }

  @override
  Future<void> clear() async {
    stored = null;
    clears++;
  }
}

class _LoginGateway implements AuthGateway {
  @override
  Future<AuthSession> login({
    required String identifier,
    required String password,
  }) async {
    return const AuthSession(
      accessToken: 'access',
      refreshToken: 'refresh',
      user: AuthUser(
        userId: 'u1',
        phoneE164: '+251911234567',
        email: 'patient@example.com',
        role: UserRole.patient,
      ),
    );
  }

  @override
  Future<void> forgotPassword({required String email}) async {}

  @override
  Future<void> logout({
    required String accessToken,
    required String refreshToken,
  }) async {}

  @override
  Future<void> register({
    required String fullName,
    String? phone,
    required String email,
    required String password,
    String? role,
  }) async {}

  @override
  Future<AuthUser> me({required String accessToken}) async =>
      throw UnimplementedError();

  @override
  Future<AuthSession> refresh({required String refreshToken}) async =>
      throw UnimplementedError();

  @override
  Future<void> resendOtp({required String email}) async {}

  @override
  Future<void> resetPassword({
    required String email,
    required String otpCode,
    required String newPassword,
  }) async {}

  @override
  Future<void> verifyOtp({
    required String email,
    required String otpCode,
  }) async {}
}

class _FakeNotifications implements NotificationGateway {
  @override
  Future<List<NotificationItem>> listNotifications({
    required String accessToken,
  }) async => const [];

  @override
  Future<void> markRead({
    required String accessToken,
    required String notificationId,
  }) async {}
}

Widget _loginApp({
  required LoginPreferences preferences,
  required AuthBloc auth,
  required AppSettingsCubit settings,
}) {
  return MultiBlocProvider(
    providers: [
      BlocProvider.value(value: settings),
      BlocProvider.value(value: auth),
    ],
    child: MaterialApp(
      theme: AppTheme.light,
      home: LoginScreen(onCreateAccount: () {}, preferences: preferences),
    ),
  );
}

void main() {
  testWidgets('login pre-fills a remembered identifier', (tester) async {
    final preferences = _FakeLoginPreferences()
      ..stored = const RememberedLogin(identifier: 'patient@example.com');
    final auth = AuthBloc(
      api: _LoginGateway(),
      tokenStorage: MemoryTokenStorage(),
    );
    final settings = AppSettingsCubit();
    addTearDown(auth.close);
    addTearDown(settings.close);

    await tester.pumpWidget(
      _loginApp(preferences: preferences, auth: auth, settings: settings),
    );
    await tester.pumpAndSettle();

    expect(find.text('patient@example.com'), findsOneWidget);
    expect(tester.widget<Checkbox>(find.byType(Checkbox)).value, isTrue);
  });

  testWidgets('signing in saves the identifier when remember me is on', (
    tester,
  ) async {
    final preferences = _FakeLoginPreferences();
    final storage = MemoryTokenStorage();
    final auth = AuthBloc(api: _LoginGateway(), tokenStorage: storage);
    final settings = AppSettingsCubit();
    addTearDown(auth.close);
    addTearDown(settings.close);

    await tester.pumpWidget(
      _loginApp(preferences: preferences, auth: auth, settings: settings),
    );
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byType(TextFormField).at(0),
      'patient@example.com',
    );
    await tester.enterText(find.byType(TextFormField).at(1), 'secret123');
    await tester.ensureVisible(find.text('Sign in'));
    await tester.tap(find.text('Sign in'));
    await tester.pump();

    expect(preferences.stored?.identifier, 'patient@example.com');
    expect(preferences.saves, 1);
    expect(auth.state, isA<AuthAuthenticated>());
    expect(await storage.getAccessToken(), 'access');
  });

  testWidgets('remember me off keeps tokens in memory only', (tester) async {
    final preferences = _FakeLoginPreferences();
    final storage = MemoryTokenStorage();
    final auth = AuthBloc(api: _LoginGateway(), tokenStorage: storage);
    final settings = AppSettingsCubit();
    addTearDown(auth.close);
    addTearDown(settings.close);

    await tester.pumpWidget(
      _loginApp(preferences: preferences, auth: auth, settings: settings),
    );
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byType(TextFormField).at(0),
      'patient@example.com',
    );
    await tester.enterText(find.byType(TextFormField).at(1), 'secret123');
    await tester.ensureVisible(find.text('Remember me'));
    await tester.tap(find.text('Remember me'));
    await tester.pump();
    await tester.ensureVisible(find.text('Sign in'));
    await tester.tap(find.text('Sign in'));
    await tester.pump();

    expect(auth.state, isA<AuthAuthenticated>());
    expect(await storage.getAccessToken(), isNull);
    expect(preferences.stored, isNull);
  });

  testWidgets('unchecking remember me clears the stored identifier', (
    tester,
  ) async {
    final preferences = _FakeLoginPreferences()
      ..stored = const RememberedLogin(identifier: 'patient@example.com');
    final auth = AuthBloc(
      api: _LoginGateway(),
      tokenStorage: MemoryTokenStorage(),
    );
    final settings = AppSettingsCubit();
    addTearDown(auth.close);
    addTearDown(settings.close);

    await tester.pumpWidget(
      _loginApp(preferences: preferences, auth: auth, settings: settings),
    );
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Remember me'));
    await tester.tap(find.text('Remember me'));
    await tester.pump();

    expect(tester.widget<Checkbox>(find.byType(Checkbox)).value, isFalse);
    expect(preferences.clears, 1);
    expect(preferences.stored, isNull);
  });

  test('shared preferences remember only the identifier', () async {
    SharedPreferences.setMockInitialValues({});
    final storage = SharedPreferencesLoginPreferences();

    expect(await storage.load(), isNull);

    await storage.save(const RememberedLogin(identifier: ' +251911234567 '));
    expect((await storage.load())?.identifier, '+251911234567');

    await storage.clear();
    expect(await storage.load(), isNull);
  });

  testWidgets('notifications no longer show the theme toggler', (tester) async {
    final settings = AppSettingsCubit();
    addTearDown(settings.close);

    await tester.pumpWidget(
      BlocProvider.value(
        value: settings,
        child: MaterialApp(
          theme: AppTheme.light,
          home: NotificationsScreen(
            accessToken: 'token',
            api: _FakeNotifications(),
            initialItems: const [],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(MediConnectThemeToggle), findsNothing);
    expect(find.text('Notifications'), findsOneWidget);
  });
}
