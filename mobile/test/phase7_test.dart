import 'package:flutter_test/flutter_test.dart';
import 'package:mediconnect_mobile/core/l10n/app_strings.dart';
import 'package:mediconnect_mobile/core/storage/secure_token_storage.dart';
import 'package:mediconnect_mobile/core/utils/ethiopian_calendar.dart';
import 'package:mediconnect_mobile/features/auth/data/auth_api_client.dart';
import 'package:mediconnect_mobile/features/auth/domain/auth_models.dart';
import 'package:mediconnect_mobile/features/auth/presentation/auth_bloc.dart';

class _FakeAuthGateway implements AuthGateway {
  bool registered = false;
  bool verified = false;
  bool loggedOut = false;

  @override
  Future<void> register({
    required String fullName,
    String? phone,
    required String email,
    required String password,
    String? role,
  }) async {
    registered = true;
  }

  @override
  Future<AuthUser> me({required String accessToken}) async =>
      throw UnimplementedError();

  @override
  Future<AuthSession> refresh({required String refreshToken}) async =>
      throw UnimplementedError();

  @override
  Future<void> verifyOtp({
    required String email,
    required String otpCode,
  }) async {
    if (otpCode != '123456') {
      throw AuthApiException('Invalid OTP code', code: 'OTP_MISMATCH');
    }
    verified = true;
  }

  @override
  Future<void> resendOtp({required String email}) async {}

  @override
  Future<AuthSession> login({
    required String identifier,
    required String password,
  }) async {
    return const AuthSession(
      accessToken: 'acc_123',
      refreshToken: 'ref_123',
      user: AuthUser(
        userId: 'u1',
        phoneE164: '+251911223344',
        email: 'abebe@example.et',
        role: UserRole.patient,
      ),
    );
  }

  @override
  Future<void> logout({
    required String accessToken,
    required String refreshToken,
  }) async {
    loggedOut = true;
  }

  @override
  Future<void> forgotPassword({required String email}) async {}

  @override
  Future<void> resetPassword({
    required String email,
    required String otpCode,
    required String newPassword,
  }) async {}
}

void main() {
  test('EthiopianDate converts Gregorian 2026-09-11 to Meskerem 1, 2019', () {
    final ec = EthiopianDate.fromGregorian(DateTime(2026, 9, 11));
    expect(ec.year, 2019);
    expect(ec.month, 1);
    expect(ec.day, 1);
    expect(ec.format(), 'Meskerem 1, 2019');
  });

  test('AppSettingsCubit toggles language and calendar', () {
    final cubit = AppSettingsCubit();
    expect(cubit.state.language, AppLanguage.en);
    cubit.toggleLanguage();
    expect(cubit.state.language, AppLanguage.am);
    cubit.toggleCalendar();
    expect(cubit.state.calendar, CalendarPreference.ec);
  });

  test('AuthBloc handles register -> OTP -> login -> logout', () async {
    final api = _FakeAuthGateway();
    final storage = MemoryTokenStorage();
    final bloc = AuthBloc(api: api, tokenStorage: storage);

    bloc.add(const AuthRegisterRequested(
      fullName: 'Abebe',
      phone: '0911223344',
      email: 'abebe@example.et',
      password: 'Password123!',
    ));
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(api.registered, isTrue);
    expect(bloc.state, isA<AuthOtpPending>());

    bloc.add(const AuthVerifyOtpRequested(
      email: 'abebe@example.et',
      otpCode: '123456',
    ));
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(api.verified, isTrue);
    expect(bloc.state, isA<AuthUnauthenticated>());

    bloc.add(const AuthLoginRequested(
      identifier: 'abebe@example.et',
      password: 'Password123!',
    ));
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(bloc.state, isA<AuthAuthenticated>());
    expect(await storage.getAccessToken(), 'acc_123');

    bloc.add(const AuthLogoutRequested());
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(api.loggedOut, isTrue);
    expect(await storage.getAccessToken(), isNull);
    expect(bloc.state, isA<AuthUnauthenticated>());
  });
}
