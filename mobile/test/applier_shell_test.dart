import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mediconnect_mobile/core/l10n/app_strings.dart';
import 'package:mediconnect_mobile/core/storage/secure_token_storage.dart';
import 'package:mediconnect_mobile/design/theme.dart';
import 'package:mediconnect_mobile/features/auth/data/auth_api_client.dart';
import 'package:mediconnect_mobile/features/auth/data/user_profile_api_client.dart';
import 'package:mediconnect_mobile/features/auth/domain/auth_models.dart';
import 'package:mediconnect_mobile/features/auth/domain/user_profile.dart';
import 'package:mediconnect_mobile/features/auth/presentation/home_shell_screen.dart';
import 'package:mediconnect_mobile/features/auth/presentation/auth_bloc.dart';
import 'package:mediconnect_mobile/features/facility_registration/data/facility_application_api_client.dart';
import 'package:mediconnect_mobile/features/facility_registration/domain/facility_application.dart';
import 'package:mediconnect_mobile/features/facility_registration/presentation/facility_registration_screen.dart';
import 'package:mediconnect_mobile/features/sync/data/local_cache_store.dart';

const _application = FacilityApplication(
  applicationId: 'app-1',
  applicationReference: 'REF-TEST-001',
  applicantUserId: 'applier-1',
  facilityName: 'Selam Hospital',
  status: FacilityApplicationStatus.submitted,
);

class _FakeFacilityGateway implements FacilityApplicationGateway {
  @override
  Future<List<FacilityApplication>> listMine({
    required String accessToken,
  }) async => [_application];

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

class _FakeProfileGateway implements UserProfileGateway {
  @override
  Future<UserProfile> getMyProfile({required String accessToken}) async =>
      const UserProfile(
        userId: 'applier-1',
        role: UserRole.applier,
        phoneE164: null,
        email: 'selam@example.et',
        preferredLang: 'en',
        calendarPref: 'GC',
        fullName: 'Selam Applier',
      );

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

class _FakeAuthGateway implements AuthGateway {
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

void main() {
  testWidgets('applier session opens Applier shell, not patient home', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final settings = AppSettingsCubit();
    final auth = AuthBloc(
      api: _FakeAuthGateway(),
      tokenStorage: MemoryTokenStorage(),
    );
    addTearDown(settings.close);
    addTearDown(auth.close);

    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider.value(value: settings),
          BlocProvider.value(value: auth),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: HomeShellScreen(
            session: const AuthSession(
              accessToken: 'token',
              refreshToken: 'refresh',
              user: AuthUser(
                userId: 'applier-1',
                phoneE164: null,
                email: 'selam@example.et',
                role: UserRole.applier,
              ),
            ),
            facilityApplicationGateway: _FakeFacilityGateway(),
            userProfileGateway: _FakeProfileGateway(),
            cacheStore: InMemoryLocalCacheStore(),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Application status'), findsOneWidget);
    expect(find.text('Welcome, Selam Applier'), findsOneWidget);
    expect(find.text('Submitted'), findsWidgets);
    expect(find.text('REF-TEST-001'), findsWidgets);
    expect(find.text('Discover'), findsNothing);
    expect(find.text('Bookings'), findsNothing);
    expect(find.byIcon(Icons.home_outlined), findsWidgets);
    expect(find.byIcon(Icons.fact_check_outlined), findsWidgets);
    expect(find.byIcon(Icons.person_outline), findsWidgets);

    await tester.tap(find.byIcon(Icons.fact_check_outlined).first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(FacilityRegistrationScreen), findsOneWidget);
    expect(find.byIcon(Icons.arrow_back), findsNothing);

    await tester.tap(find.byIcon(Icons.person_outline).first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Applier'), findsWidgets);
    expect(find.byTooltip('Edit Profile'), findsOneWidget);
  });
}
