import 'package:flutter_test/flutter_test.dart';
import 'package:mediconnect_mobile/core/storage/secure_token_storage.dart';
import 'package:mediconnect_mobile/features/auth/data/auth_api_client.dart';
import 'package:mediconnect_mobile/features/auth/domain/auth_models.dart';
import 'package:mediconnect_mobile/main.dart';

class _NoopAuthGateway implements AuthGateway {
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
  Future<void> verifyOtp({
    required String email,
    required String otpCode,
  }) async {}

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
  testWidgets('MediConnectApp renders Sign in screen', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MediConnectApp(
        authGateway: _NoopAuthGateway(),
        tokenStorage: MemoryTokenStorage(),
        showSplash: false,
      ),
    );
    expect(find.text('MediConnect'), findsOneWidget);
    expect(find.text('Sign in'), findsAtLeastNWidgets(1));
  });
}
