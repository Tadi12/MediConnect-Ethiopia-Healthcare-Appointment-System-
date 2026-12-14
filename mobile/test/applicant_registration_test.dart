import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mediconnect_mobile/core/l10n/app_strings.dart';
import 'package:mediconnect_mobile/core/storage/secure_token_storage.dart';
import 'package:mediconnect_mobile/design/theme.dart';
import 'package:mediconnect_mobile/features/auth/data/auth_api_client.dart';
import 'package:mediconnect_mobile/features/auth/domain/auth_models.dart';
import 'package:mediconnect_mobile/features/auth/presentation/applicant_registration_screen.dart';
import 'package:mediconnect_mobile/features/auth/presentation/auth_bloc.dart';

class _RecordingAuthGateway implements AuthGateway {
  String? registeredPhone;
  String? registeredEmail;
  String? registeredRole;
  bool registered = false;

  @override
  Future<void> register({
    required String fullName,
    String? phone,
    required String email,
    required String password,
    String? role,
  }) async {
    registered = true;
    registeredPhone = phone;
    registeredEmail = email;
    registeredRole = role;
  }

  @override
  Future<AuthUser> me({required String accessToken}) async =>
      throw UnimplementedError();

  @override
  Future<AuthSession> refresh({required String refreshToken}) async =>
      throw UnimplementedError();

  @override
  Future<AuthSession> login({
    required String identifier,
    required String password,
  }) async => throw UnimplementedError();

  @override
  Future<void> logout({
    required String accessToken,
    required String refreshToken,
  }) async {}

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
  testWidgets('applicant registration has no phone field and sends no phone', (
    tester,
  ) async {
    final gateway = _RecordingAuthGateway();
    final auth = AuthBloc(api: gateway, tokenStorage: MemoryTokenStorage());
    final settings = AppSettingsCubit();
    addTearDown(auth.close);
    addTearDown(settings.close);

    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider.value(value: settings),
          BlocProvider.value(value: auth),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: ApplicantRegistrationScreen(onBackToLogin: () {}),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.phone_outlined), findsNothing);
    expect(find.text('+251 911 234 567'), findsNothing);
    expect(find.byType(TextFormField), findsNWidgets(4));

    await tester.enterText(
      find.byType(TextFormField).at(0),
      'Selamawit Tesfaye',
    );
    await tester.enterText(
      find.byType(TextFormField).at(1),
      'selamawit@example.et',
    );
    await tester.enterText(find.byType(TextFormField).at(2), 'password123');
    await tester.enterText(find.byType(TextFormField).at(3), 'password123');
    await tester.ensureVisible(find.text('Register as Applicant'));
    await tester.tap(find.text('Register as Applicant'));
    await tester.pump();
    await tester.pump();

    expect(gateway.registered, isTrue);
    expect(gateway.registeredPhone, isNull);
    expect(gateway.registeredRole, 'APPLIER');
    expect(gateway.registeredEmail, 'selamawit@example.et');
  });
}
