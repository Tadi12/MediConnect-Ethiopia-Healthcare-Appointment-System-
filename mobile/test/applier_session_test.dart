import 'package:flutter_test/flutter_test.dart';
import 'package:mediconnect_mobile/core/storage/secure_token_storage.dart';
import 'package:mediconnect_mobile/features/auth/data/auth_api_client.dart';
import 'package:mediconnect_mobile/features/auth/domain/auth_models.dart';
import 'package:mediconnect_mobile/features/auth/presentation/auth_bloc.dart';

class _RestoreGateway implements AuthGateway {
  AuthUser? meUser;
  bool meExpires = false;
  AuthSession? refreshed;
  bool refreshRejects = false;
  bool refreshCalled = false;

  @override
  Future<AuthUser> me({required String accessToken}) async {
    if (meExpires) {
      throw AuthApiException('Token expired', statusCode: 401);
    }
    return meUser!;
  }

  @override
  Future<AuthSession> refresh({required String refreshToken}) async {
    refreshCalled = true;
    if (refreshRejects) {
      throw AuthApiException('Invalid refresh token', statusCode: 401);
    }
    return refreshed!;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

const _applier = AuthUser(
  userId: 'applier-1',
  phoneE164: null,
  email: 'selam@example.et',
  role: UserRole.applier,
);

const _patientSession = AuthSession(
  accessToken: 'new-access',
  refreshToken: 'new-refresh',
  user: AuthUser(
    userId: 'patient-1',
    phoneE164: '+251911223344',
    email: 'abebe@example.et',
    role: UserRole.patient,
  ),
);

Future<AuthBloc> _blocWithTokens(
  _RestoreGateway gateway,
  MemoryTokenStorage storage,
) async {
  await storage.saveTokens(accessToken: 'access', refreshToken: 'refresh');
  return AuthBloc(api: gateway, tokenStorage: storage);
}

void main() {
  test('restore with valid access token returns the backend role', () async {
    final gateway = _RestoreGateway()..meUser = _applier;
    final storage = MemoryTokenStorage();
    final bloc = await _blocWithTokens(gateway, storage);
    addTearDown(bloc.close);

    bloc.add(const AuthSessionRestoreRequested());
    final state = await bloc.stream.firstWhere((s) => s is AuthAuthenticated);

    expect((state as AuthAuthenticated).session.user.role, UserRole.applier);
    expect(gateway.refreshCalled, isFalse);
  });

  test('restore refreshes an expired access token', () async {
    final gateway = _RestoreGateway()
      ..meExpires = true
      ..refreshed = _patientSession;
    final storage = MemoryTokenStorage();
    final bloc = await _blocWithTokens(gateway, storage);
    addTearDown(bloc.close);

    bloc.add(const AuthSessionRestoreRequested());
    final state = await bloc.stream.firstWhere((s) => s is AuthAuthenticated);

    expect((state as AuthAuthenticated).session.accessToken, 'new-access');
    expect(state.session.user.role, UserRole.patient);
    expect(await storage.getAccessToken(), 'new-access');
  });

  test('restore clears tokens when the session is rejected', () async {
    final gateway = _RestoreGateway()
      ..meExpires = true
      ..refreshRejects = true;
    final storage = MemoryTokenStorage();
    final bloc = await _blocWithTokens(gateway, storage);
    addTearDown(bloc.close);

    bloc.add(const AuthSessionRestoreRequested());
    await bloc.stream.firstWhere(
      (s) => s is AuthUnauthenticated && s.message == null,
    );

    expect(await storage.getAccessToken(), isNull);
    expect(await storage.getRefreshToken(), isNull);
  });
}
