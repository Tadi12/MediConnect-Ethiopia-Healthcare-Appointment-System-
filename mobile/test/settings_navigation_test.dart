import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mediconnect_mobile/core/l10n/app_strings.dart';
import 'package:mediconnect_mobile/core/storage/secure_token_storage.dart';
import 'package:mediconnect_mobile/design/theme.dart';
import 'package:mediconnect_mobile/features/auth/data/auth_api_client.dart';
import 'package:mediconnect_mobile/features/auth/domain/auth_models.dart';
import 'package:mediconnect_mobile/features/auth/presentation/accessibility_settings_screen.dart';
import 'package:mediconnect_mobile/features/auth/presentation/auth_bloc.dart';
import 'package:mediconnect_mobile/features/auth/presentation/home_shell_screen.dart';
import 'package:mediconnect_mobile/features/auth/presentation/settings_screen.dart';
import 'package:mediconnect_mobile/features/booking/data/booking_api_client.dart';
import 'package:mediconnect_mobile/features/booking/domain/booking_models.dart';
import 'package:mediconnect_mobile/features/discovery/data/discovery_api_client.dart';
import 'package:mediconnect_mobile/features/discovery/domain/discovery_models.dart';
import 'package:mediconnect_mobile/features/notifications/data/notification_api_client.dart';
import 'package:mediconnect_mobile/features/qr/data/checkin_api_client.dart';
import 'package:mediconnect_mobile/features/schedules/data/doctor_management_api_client.dart';
import 'package:mediconnect_mobile/features/schedules/presentation/doctor_profile_editor_screen.dart';
import 'package:mediconnect_mobile/features/sync/data/local_cache_store.dart';
import 'package:mediconnect_mobile/features/sync/data/sync_api_client.dart';

class _FakeAuthGateway implements AuthGateway {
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
  Future<void> register({
    required String email,
    required String fullName,
    required String phone,
    required String password,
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

class _FakeDiscoveryGateway implements DiscoveryGateway {
  @override
  Future<List<FacilitySummary>> listFacilities({String? query}) async => [];
  @override
  Future<List<DoctorSummary>> listDoctors({
    String? facilityId,
    String? query,
  }) async => [];
}

class _FakeBookingGateway implements BookingGateway {
  @override
  Future<AppointmentItem> cancelAppointment({
    required String accessToken,
    required String appointmentId,
  }) async => throw UnimplementedError();
  @override
  Future<AppointmentItem> createAppointment({
    required String accessToken,
    required String doctorId,
    required String facilityId,
    required String slotId,
    required String idempotencyKey,
    String visitType = 'INITIAL',
    String? reasonForVisit,
  }) async => throw UnimplementedError();
  @override
  Future<List<TimeSlotItem>> getDoctorSlots({
    required String accessToken,
    required String doctorId,
    required String dateYmd,
  }) async => [];
  @override
  Future<List<AppointmentItem>> getMyAppointments({
    required String accessToken,
  }) async => [];
  @override
  Future<List<AppointmentItem>> getStaffQueue({
    required String accessToken,
  }) async => [];
  @override
  Future<List<AppointmentItem>> getDoctorQueue({
    required String accessToken,
  }) async => [];
  @override
  Future<AppointmentItem> updateStatus({
    required String accessToken,
    required String appointmentId,
    required String status,
    String? rejectionReason,
    String? consultationSummary,
    String? followUpRecommendation,
  }) async => throw UnimplementedError();
  @override
  Future<AppointmentItem> rescheduleAppointment({
    required String accessToken,
    required String appointmentId,
    required String newSlotId,
  }) async => throw UnimplementedError();
  @override
  Future<void> submitReview({
    required String accessToken,
    required String appointmentId,
    required int rating,
    String? comment,
  }) async {}
}

class _FakeCheckInGateway implements CheckInGateway {
  @override
  Future<void> checkIn({
    required String accessToken,
    required String appointmentId,
    required String method,
  }) async {}
  @override
  Future<Map<String, dynamic>> verifyQr({
    required String accessToken,
    required Map<String, dynamic> payload,
  }) async => {};
  @override
  Future<List<Map<String, dynamic>>> getDailyQueue({
    required String accessToken,
    required String dateYmd,
    required String facilityId,
  }) async => [];
}

class _FakeSyncGateway implements SyncGateway {
  @override
  Future<SyncPullResponse> pullDelta({
    required String accessToken,
    String? sinceUtc,
  }) async => const SyncPullResponse(
    appointments: [],
    serverTimeUtc: '2026-12-06T20:30:00Z',
  );
  @override
  Future<List<SyncPushResultItem>> pushQueue({
    required String accessToken,
    required List<QueuedSyncItem> items,
  }) async => [];
}

class _FakeNotificationGateway implements NotificationGateway {
  @override
  Future<List<NotificationItem>> listNotifications({
    required String accessToken,
  }) async => [];
  @override
  Future<void> markRead({
    required String accessToken,
    required String notificationId,
  }) async {}
}

class _FakeDoctorManagementGateway implements DoctorManagementGateway {
  static const _profile = DoctorProfileDetail(
    doctorId: 'd1',
    facilityId: 'f1',
    fullName: 'Dr. Selamawit Tadesse',
    licenseNumber: 'LIC-1',
    consultationFeeEtb: 500,
    spokenLanguages: 'English, Amharic',
    isActive: true,
  );

  @override
  Future<DoctorProfileDetail> getMyProfile({
    required String accessToken,
  }) async => _profile;
  @override
  Future<DoctorProfileDetail> getDoctorProfile({
    required String doctorId,
  }) async => _profile;
  @override
  Future<DoctorProfileDetail> updateMyProfile({
    required String accessToken,
    String? fullName,
    String? qualification,
    String? bio,
    double? consultationFeeEtb,
    String? spokenLanguages,
    String? profilePictureUrl,
    int? yearsExperience,
    DoctorNotificationPreferences? notificationPreferences,
  }) async => _profile;
  @override
  Future<DoctorProfileDetail> uploadMyAvatar({
    required String accessToken,
    required String mimeType,
    required List<int> bytes,
  }) async => _profile;
  @override
  Future<List<SpecializationItem>> listSpecializations() async => [];
  @override
  Future<List<DoctorProfileDetail>> listFacilityDoctors({
    required String facilityId,
  }) async => [];
  @override
  Future<DoctorProfileDetail> createDoctorAccount({
    required String accessToken,
    required String facilityId,
    required String specializationId,
    required String fullName,
    required String email,
    required String phone,
    required String password,
    required String licenseNumber,
    String? qualification,
    double consultationFeeEtb = 0,
  }) async => _profile;
  @override
  Future<void> setDoctorActive({
    required String accessToken,
    required String doctorId,
    required bool isActive,
  }) async {}
  @override
  Future<List<FacilityStaffItem>> listFacilityStaff({
    required String accessToken,
    String? query,
  }) async => [];
  @override
  Future<FacilityStaffItem> createReceptionistAccount({
    required String accessToken,
    required String facilityId,
    required String fullName,
    required String email,
    required String phone,
    required String password,
  }) async => throw UnimplementedError();
  @override
  Future<void> setStaffActive({
    required String accessToken,
    required String userId,
    required bool isActive,
  }) async {}
}

void _setSurface(WidgetTester tester) {
  tester.view.physicalSize = const Size(420, 900);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

Future<AppSettingsCubit> _pumpShell(WidgetTester tester, UserRole role) async {
  _setSurface(tester);
  final cubit = AppSettingsCubit();
  final bloc = AuthBloc(
    api: _FakeAuthGateway(),
    tokenStorage: MemoryTokenStorage(),
  );
  addTearDown(cubit.close);
  addTearDown(bloc.close);
  await tester.pumpWidget(
    MultiBlocProvider(
      providers: [
        BlocProvider<AppSettingsCubit>.value(value: cubit),
        BlocProvider<AuthBloc>.value(value: bloc),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: HomeShellScreen(
          session: AuthSession(
            accessToken: 'preview',
            refreshToken: 'preview',
            user: AuthUser(
              userId: '1',
              phoneE164: '+251911223344',
              email: 'user@example.et',
              role: role,
            ),
          ),
          discoveryGateway: _FakeDiscoveryGateway(),
          bookingGateway: _FakeBookingGateway(),
          checkInGateway: _FakeCheckInGateway(),
          syncGateway: _FakeSyncGateway(),
          notificationGateway: _FakeNotificationGateway(),
          doctorManagementGateway: _FakeDoctorManagementGateway(),
          cacheStore: InMemoryLocalCacheStore(),
        ),
      ),
    ),
  );
  await tester.pump();
  return cubit;
}

Future<void> _exerciseSettings(
  WidgetTester tester,
  AppSettingsCubit cubit,
) async {
  // Calendar and Language live in Settings now, not on the Profile page.
  expect(find.text('Gregorian'), findsNothing);
  expect(find.text('Accessibility'), findsNothing);

  await tester.ensureVisible(
    find.widgetWithText(ListTile, 'Settings').first,
  );
  await tester.tap(find.widgetWithText(ListTile, 'Settings').first);
  await tester.pumpAndSettle();
  expect(find.byType(SettingsScreen), findsOneWidget);
  expect(find.text('Calendar'), findsOneWidget);
  expect(find.text('Language'), findsOneWidget);
  expect(find.text('Accessibility'), findsWidgets);

  await tester.tap(find.widgetWithText(ListTile, 'Calendar'));
  await tester.pumpAndSettle();
  expect(cubit.state.calendar, CalendarPreference.ec);
  expect(find.text("Ge'ez"), findsWidgets);

  await tester.tap(find.widgetWithText(ListTile, 'Language'));
  await tester.pumpAndSettle();
  expect(cubit.state.language, AppLanguage.am);
  expect(find.text('አማርኛ'), findsWidgets);

  // Titles follow the selected language, so find the tile by its subtitle.
  await tester.tap(
    find.widgetWithText(ListTile, 'Text, contrast, and voice options'),
  );
  await tester.pumpAndSettle();
  expect(find.byType(AccessibilitySettingsScreen), findsOneWidget);

  await tester.tap(find.byTooltip('Back to Profile and Settings'));
  await tester.pumpAndSettle();
  expect(find.byType(SettingsScreen), findsOneWidget);

  await tester.tap(find.byTooltip('Back to Profile'));
  await tester.pumpAndSettle();
  expect(find.byType(SettingsScreen), findsNothing);
  expect(find.widgetWithText(ListTile, 'Settings'), findsWidgets);
}

void main() {
  for (final role in [
    UserRole.patient,
    UserRole.facilityAdmin,
    UserRole.checkInStaff,
    UserRole.systemAdmin,
  ]) {
    testWidgets('Settings reachable from Profile for $role', (tester) async {
      final cubit = await _pumpShell(tester, role);
      await tester.tap(find.byIcon(Icons.person_outline).first);
      await tester.pumpAndSettle();
      await _exerciseSettings(tester, cubit);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Settings reachable from doctor Profile editor', (tester) async {
    _setSurface(tester);
    final cubit = AppSettingsCubit();
    addTearDown(cubit.close);
    await tester.pumpWidget(
      BlocProvider<AppSettingsCubit>.value(
        value: cubit,
        child: MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: SafeArea(
              child: DoctorProfileEditorScreen(
                accessToken: 'preview',
                email: 'doctor@example.et',
                api: _FakeDoctorManagementGateway(),
                onSignOut: () {},
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    // The editor no longer carries its own language picker.
    expect(find.text('Language / ቋንቋ'), findsNothing);
    // The Settings section sits at the bottom of the editor's ListView;
    // drag until the tile (unique subtitle) is built.
    for (var i = 0; i < 12; i++) {
      if (find
          .text('Calendar, language, and accessibility')
          .evaluate()
          .isNotEmpty) {
        break;
      }
      await tester.drag(find.byType(ListView), const Offset(0, -300));
      await tester.pumpAndSettle();
    }
    await _exerciseSettings(tester, cubit);
    expect(tester.takeException(), isNull);
  });
}
