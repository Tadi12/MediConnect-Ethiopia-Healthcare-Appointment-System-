import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'core/l10n/app_strings.dart';
import 'core/storage/secure_token_storage.dart';
import 'design/theme.dart';
import 'features/auth/data/auth_api_client.dart';
import 'features/auth/presentation/auth_bloc.dart';
import 'features/auth/presentation/forgot_password_screen.dart';
import 'features/auth/presentation/home_shell_screen.dart';
import 'features/auth/presentation/login_screen.dart';
import 'features/auth/presentation/otp_verify_screen.dart';
import 'features/auth/presentation/register_screen.dart';

void main() {
  runApp(const MediConnectApp());
}

class MediConnectApp extends StatelessWidget {
  const MediConnectApp({
    super.key,
    this.authGateway,
    this.tokenStorage,
  });

  final AuthGateway? authGateway;
  final TokenStorage? tokenStorage;

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider(create: (_) => AppSettingsCubit()),
        BlocProvider(
          create: (_) => AuthBloc(
            api: authGateway ?? AuthApiClient(),
            tokenStorage: tokenStorage ?? SecureTokenStorage(),
          ),
        ),
      ],
      child: BlocBuilder<AppSettingsCubit, AppSettingsState>(
        builder: (context, settings) {
          return MaterialApp(
            title: 'MediConnect Ethiopia',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light,
            darkTheme: AppTheme.dark,
            themeMode: settings.themeMode,
            home: const _AuthGate(),
          );
        },
      ),
    );
  }
}

class _AuthGate extends StatefulWidget {
  const _AuthGate();

  @override
  State<_AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<_AuthGate> {
  bool _showRegister = false;
  bool _showForgotPassword = false;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AuthBloc, AuthState>(
      builder: (context, state) {
        if (state is AuthAuthenticated) {
          return HomeShellScreen(session: state.session);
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
        if (_showRegister) {
          return RegisterScreen(
            onBackToLogin: () => setState(() => _showRegister = false),
          );
        }
        return LoginScreen(
          onCreateAccount: () => setState(() => _showRegister = true),
          onForgotPassword: () => setState(() => _showForgotPassword = true),
        );
      },
    );
  }
}
