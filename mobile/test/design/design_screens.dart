import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mediconnect_mobile/core/l10n/app_strings.dart';
import 'package:mediconnect_mobile/core/storage/secure_token_storage.dart';
import 'package:mediconnect_mobile/features/auth/data/auth_api_client.dart';
import 'package:mediconnect_mobile/features/auth/domain/auth_models.dart';
import 'package:mediconnect_mobile/features/auth/presentation/auth_bloc.dart';
import 'package:mediconnect_mobile/features/auth/presentation/home_shell_screen.dart';
import 'package:mediconnect_mobile/features/auth/presentation/login_screen.dart';
import 'package:mediconnect_mobile/features/auth/presentation/otp_verify_screen.dart';
import 'package:mediconnect_mobile/features/auth/presentation/register_screen.dart';

class _PreviewAuthGateway implements AuthGateway {
  @override
  Future<AuthSession> login({
    required String identifier,
    required String password,
  }) async {
    throw UnimplementedError();
  }

  @override
  Future<void> logout({
    required String accessToken,
    required String refreshToken,
  }) async {}

  @override
  Future<void> register({
    required String fullName,
    required String phone,
    required String email,
    required String password,
  }) async {}

  @override
  Future<void> resendOtp({required String email}) async {}

  @override
  Future<void> verifyOtp({
    required String email,
    required String otpCode,
  }) async {}
}

Widget _wrap(Widget child, {AuthState? initialState}) {
  final bloc = AuthBloc(
    api: _PreviewAuthGateway(),
    tokenStorage: MemoryTokenStorage(),
  );
  if (initialState != null) {
    // ignore: invalid_use_of_visible_for_testing_member
    bloc.emit(initialState);
  }
  return MultiBlocProvider(
    providers: [
      BlocProvider(create: (_) => AppSettingsCubit()),
      BlocProvider.value(value: bloc),
    ],
    child: child,
  );
}

const longEmail =
    'internationalization.considerations.patient@mediconnect-ethiopia.org';

final Map<String, Widget Function()> designScreens = {
  'login_idle': () => _wrap(LoginScreen(onCreateAccount: () {})),
  'login_error_long': () => _wrap(
        LoginScreen(onCreateAccount: () {}),
        initialState: const AuthUnauthenticated(
          message:
              'Could not verify credentials for $longEmail. Check your email and password and try again.',
        ),
      ),
  'register_idle': () => _wrap(RegisterScreen(onBackToLogin: () {})),
  'otp_pending': () => _wrap(
        const OtpVerifyScreen(
          email: longEmail,
          feedback: 'A new code was sent to your email.',
        ),
      ),
  'home_shell': () => _wrap(
        const HomeShellScreen(
          session: AuthSession(
            accessToken: 'preview',
            refreshToken: 'preview',
            user: AuthUser(
              userId: '1',
              phoneE164: '+251911223344',
              email: 'abebe@example.et',
              role: UserRole.patient,
            ),
          ),
        ),
      ),
};
