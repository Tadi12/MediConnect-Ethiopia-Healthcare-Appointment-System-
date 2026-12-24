import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/storage/secure_token_storage.dart';
import '../data/auth_api_client.dart';
import '../domain/auth_models.dart';

abstract class AuthEvent extends Equatable {
  const AuthEvent();
  @override
  List<Object?> get props => [];
}

class AuthLoginRequested extends AuthEvent {
  const AuthLoginRequested({
    required this.identifier,
    required this.password,
    this.rememberMe = true,
  });
  final String identifier;
  final String password;
  final bool rememberMe;
  @override
  List<Object?> get props => [identifier, password, rememberMe];
}

class AuthRegisterRequested extends AuthEvent {
  const AuthRegisterRequested({
    required this.fullName,
    this.phone,
    required this.email,
    required this.password,
    this.role = 'PATIENT',
  });
  final String fullName;
  final String? phone;
  final String email;
  final String password;
  final String role;
  @override
  List<Object?> get props => [fullName, phone, email, password, role];
}

class AuthSessionRestoreRequested extends AuthEvent {
  const AuthSessionRestoreRequested();
}

class AuthVerifyOtpRequested extends AuthEvent {
  const AuthVerifyOtpRequested({required this.email, required this.otpCode});
  final String email;
  final String otpCode;
  @override
  List<Object?> get props => [email, otpCode];
}

class AuthResendOtpRequested extends AuthEvent {
  const AuthResendOtpRequested({required this.email});
  final String email;
  @override
  List<Object?> get props => [email];
}

class AuthLogoutRequested extends AuthEvent {
  const AuthLogoutRequested();
}

class AuthSessionRefreshRequested extends AuthEvent {
  const AuthSessionRefreshRequested();
}

abstract class AuthState extends Equatable {
  const AuthState();
  @override
  List<Object?> get props => [];
}

class AuthUnauthenticated extends AuthState {
  const AuthUnauthenticated({this.message, this.isSuccess = false});
  final String? message;
  final bool isSuccess;
  @override
  List<Object?> get props => [message, isSuccess];
}

class AuthLoading extends AuthState {
  const AuthLoading();
}

class AuthOtpPending extends AuthState {
  const AuthOtpPending({required this.email, this.feedback});
  final String email;
  final String? feedback;
  @override
  List<Object?> get props => [email, feedback];
}

class AuthAuthenticated extends AuthState {
  const AuthAuthenticated(this.session);
  final AuthSession session;
  @override
  List<Object?> get props => [session];
}

class AuthBloc extends Bloc<AuthEvent, AuthState> {
  AuthBloc({
    required this.api,
    required this.tokenStorage,
    this.tokenRefreshInterval,
  }) : super(const AuthUnauthenticated()) {
    on<AuthLoginRequested>(_onLogin);
    on<AuthRegisterRequested>(_onRegister);
    on<AuthSessionRestoreRequested>(_onRestoreSession);
    on<AuthVerifyOtpRequested>(_onVerifyOtp);
    on<AuthResendOtpRequested>(_onResendOtp);
    on<AuthLogoutRequested>(_onLogout);
    on<AuthSessionRefreshRequested>(_onSessionRefresh);
  }

  final AuthGateway api;
  final TokenStorage tokenStorage;

  /// When set, the access token is refreshed on this interval so the signed-in
  /// session stays alive without restarting the app.
  final Duration? tokenRefreshInterval;

  Timer? _refreshTimer;
  bool _rememberSession = true;

  void _startRefreshTimer() {
    _refreshTimer?.cancel();
    final interval = tokenRefreshInterval;
    if (interval == null) return;
    _refreshTimer = Timer.periodic(
      interval,
      (_) => add(const AuthSessionRefreshRequested()),
    );
  }

  void _stopRefreshTimer() {
    _refreshTimer?.cancel();
    _refreshTimer = null;
  }

  @override
  Future<void> close() {
    _stopRefreshTimer();
    return super.close();
  }

  Future<void> _onLogin(
    AuthLoginRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(const AuthLoading());
    try {
      final session = await api.login(
        identifier: event.identifier,
        password: event.password,
      );
      _rememberSession = event.rememberMe;
      if (event.rememberMe) {
        await tokenStorage.saveTokens(
          accessToken: session.accessToken,
          refreshToken: session.refreshToken,
        );
      } else {
        await tokenStorage.clearTokens();
      }
      emit(AuthAuthenticated(session));
      _startRefreshTimer();
    } on AuthApiException catch (e) {
      if (e.code == 'EMAIL_NOT_VERIFIED' && event.identifier.contains('@')) {
        emit(AuthOtpPending(email: event.identifier, feedback: e.message));
      } else {
        emit(AuthUnauthenticated(message: e.message));
      }
    } catch (_) {
      emit(
        const AuthUnauthenticated(
          message: 'Could not reach the server. Check your connection and try again.',
        ),
      );
    }
  }

  Future<void> _onRegister(
    AuthRegisterRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(const AuthLoading());
    try {
      await api.register(
        fullName: event.fullName,
        phone: event.phone,
        email: event.email,
        password: event.password,
        role: event.role,
      );
      emit(AuthOtpPending(email: event.email));
    } on AuthApiException catch (e) {
      emit(AuthUnauthenticated(message: e.message));
    } catch (_) {
      emit(
        const AuthUnauthenticated(
          message: 'Could not reach the server. Check your connection and try again.',
        ),
      );
    }
  }

  Future<void> _onRestoreSession(
    AuthSessionRestoreRequested event,
    Emitter<AuthState> emit,
  ) async {
    final accessToken = await tokenStorage.getAccessToken();
    final refreshToken = await tokenStorage.getRefreshToken();
    if (accessToken == null && refreshToken == null) return;

    try {
      if (accessToken != null) {
        try {
          final user = await api.me(accessToken: accessToken);
          emit(
            AuthAuthenticated(
              AuthSession(
                accessToken: accessToken,
                refreshToken: refreshToken ?? '',
                user: user,
              ),
            ),
          );
          return;
        } on AuthApiException catch (e) {
          if (e.statusCode != 401 || refreshToken == null) rethrow;
        }
      }
      final session = await api.refresh(refreshToken: refreshToken!);
      _rememberSession = true;
      await tokenStorage.saveTokens(
        accessToken: session.accessToken,
        refreshToken: session.refreshToken,
      );
      emit(AuthAuthenticated(session));
      _startRefreshTimer();
    } on AuthApiException catch (e) {
      if (e.statusCode == 401) await tokenStorage.clearTokens();
      emit(const AuthUnauthenticated());
    } catch (_) {
      emit(const AuthUnauthenticated());
    }
  }

  Future<void> _onVerifyOtp(
    AuthVerifyOtpRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(const AuthLoading());
    try {
      await api.verifyOtp(email: event.email, otpCode: event.otpCode);
      emit(
        const AuthUnauthenticated(
          message: 'Email verified. Sign in with your email and password.',
          isSuccess: true,
        ),
      );
    } on AuthApiException catch (e) {
      emit(AuthOtpPending(email: event.email, feedback: e.message));
    } catch (_) {
      emit(
        AuthOtpPending(
          email: event.email,
          feedback:
              'Could not verify code. Check your connection and try again.',
        ),
      );
    }
  }

  Future<void> _onResendOtp(
    AuthResendOtpRequested event,
    Emitter<AuthState> emit,
  ) async {
    try {
      await api.resendOtp(email: event.email);
      emit(
        AuthOtpPending(
          email: event.email,
          feedback: 'A new code was sent to your email.',
        ),
      );
    } on AuthApiException catch (e) {
      emit(AuthOtpPending(email: event.email, feedback: e.message));
    }
  }

  Future<void> _onLogout(
    AuthLogoutRequested event,
    Emitter<AuthState> emit,
  ) async {
    final access = await tokenStorage.getAccessToken();
    final refresh = await tokenStorage.getRefreshToken();
    if (access != null && refresh != null) {
      try {
        await api.logout(accessToken: access, refreshToken: refresh);
      } catch (_) {}
    }
    _stopRefreshTimer();
    await tokenStorage.clearTokens();
    emit(const AuthUnauthenticated());
  }

  Future<void> _onSessionRefresh(
    AuthSessionRefreshRequested event,
    Emitter<AuthState> emit,
  ) async {
    final current = state;
    if (current is! AuthAuthenticated) return;
    try {
      final session = await api.refresh(
        refreshToken: current.session.refreshToken,
      );
      if (_rememberSession) {
        await tokenStorage.saveTokens(
          accessToken: session.accessToken,
          refreshToken: session.refreshToken,
        );
      }
      if (state is! AuthAuthenticated) return;
      emit(AuthAuthenticated(session));
    } on AuthApiException catch (e) {
      if (e.statusCode == 401) {
        _stopRefreshTimer();
        await tokenStorage.clearTokens();
        emit(const AuthUnauthenticated());
      }
    } catch (_) {
      // Keep the session on network errors; try again on the next tick.
    }
  }
}
