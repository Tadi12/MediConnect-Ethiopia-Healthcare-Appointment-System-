import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mediconnect_mobile/core/l10n/app_strings.dart';
import 'package:mediconnect_mobile/core/storage/secure_token_storage.dart';
import 'package:mediconnect_mobile/features/auth/data/auth_api_client.dart';
import 'package:mediconnect_mobile/features/auth/domain/auth_models.dart';
import 'package:mediconnect_mobile/features/auth/presentation/auth_bloc.dart';
import 'package:mediconnect_mobile/features/auth/presentation/forgot_password_screen.dart';
import 'package:mediconnect_mobile/features/auth/presentation/accessible_patient_experience_screen.dart';
import 'package:mediconnect_mobile/features/auth/presentation/high_contrast_settings_screen.dart';
import 'package:mediconnect_mobile/features/auth/presentation/voice_assistance_screen.dart';
import 'package:mediconnect_mobile/features/auth/presentation/home_shell_screen.dart';
import 'package:mediconnect_mobile/features/auth/presentation/login_screen.dart';
import 'package:mediconnect_mobile/features/auth/presentation/otp_verify_screen.dart';
import 'package:mediconnect_mobile/features/auth/presentation/register_screen.dart';
import 'package:mediconnect_mobile/features/auth/presentation/welcome_screen.dart';
import 'package:mediconnect_mobile/features/auth/presentation/accessibility_settings_screen.dart';
import 'package:mediconnect_mobile/features/auth/presentation/settings_screen.dart';
import 'package:mediconnect_mobile/features/auth/data/user_profile_api_client.dart';
import 'package:mediconnect_mobile/features/auth/domain/user_profile.dart';
import 'package:mediconnect_mobile/features/auth/presentation/edit_profile_screen.dart';
import 'package:mediconnect_mobile/features/booking/data/booking_api_client.dart';
import 'package:mediconnect_mobile/features/booking/presentation/booking_bloc.dart';
import 'package:mediconnect_mobile/features/booking/presentation/bookings_screen.dart';
import 'package:mediconnect_mobile/features/booking/domain/booking_models.dart';
import 'package:mediconnect_mobile/features/booking/presentation/qr_ticket_screen.dart';
import 'package:mediconnect_mobile/features/booking/presentation/slot_booking_screen.dart';
import 'package:mediconnect_mobile/features/booking/presentation/staff_approvals_screen.dart';
import 'package:mediconnect_mobile/features/discovery/data/discovery_api_client.dart';
import 'package:mediconnect_mobile/features/discovery/domain/discovery_models.dart';
import 'package:mediconnect_mobile/features/discovery/presentation/directions_screen.dart';
import 'package:mediconnect_mobile/features/discovery/presentation/location_permission_screen.dart';
import 'package:mediconnect_mobile/features/notifications/data/notification_api_client.dart';
import 'package:mediconnect_mobile/features/notifications/presentation/notifications_screen.dart';
import 'package:mediconnect_mobile/features/qr/data/checkin_api_client.dart';
import 'package:mediconnect_mobile/features/qr/presentation/staff_checkin_screen.dart';
import 'package:mediconnect_mobile/features/reports/data/report_api_client.dart';
import 'package:mediconnect_mobile/features/reports/presentation/facility_reports_screen.dart';
import 'package:mediconnect_mobile/features/schedules/data/schedule_api_client.dart';
import 'package:mediconnect_mobile/features/schedules/presentation/doctor_schedule_screen.dart';
import 'package:mediconnect_mobile/features/sync/data/local_cache_store.dart';
import 'package:mediconnect_mobile/features/sync/data/sync_api_client.dart';
import 'package:mediconnect_mobile/features/sync/presentation/sync_cubit.dart';

class _PreviewAuthGateway implements AuthGateway {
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
  @override
  Future<void> forgotPassword({required String email}) async {}
  @override
  Future<void> resetPassword({
    required String email,
    required String otpCode,
    required String newPassword,
  }) async {}
}

class _PreviewDiscoveryGateway implements DiscoveryGateway {
  @override
  Future<List<FacilitySummary>> listFacilities({String? query}) async => const [
    FacilitySummary(
      facilityId: 'f1',
      name: 'Black Lion Specialized Hospital',
      facilityType: 'Public Referral Hospital',
      city: 'Addis Ababa',
      subCity: 'Lideta',
      address: 'Churchill Ave, Addis Ababa',
      approvalPolicy: 'MANUAL',
      averageRating: 4.8,
    ),
  ];
  @override
  Future<List<DoctorSummary>> listDoctors({
    String? facilityId,
    String? query,
  }) async => const [];
}

class _PreviewBookingGateway implements BookingGateway {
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
  }) async => const [];
  @override
  Future<List<AppointmentItem>> getMyAppointments({
    required String accessToken,
  }) async => const [];
  @override
  Future<List<AppointmentItem>> getStaffQueue({
    required String accessToken,
  }) async => const [];
  @override
  Future<List<AppointmentItem>> getDoctorQueue({
    required String accessToken,
  }) async => const [];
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

class _PreviewNotificationGateway implements NotificationGateway {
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

class _PreviewCheckInGateway implements CheckInGateway {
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
    required String facilityId,
    required String dateYmd,
  }) async => const [];
}

class _PreviewUserProfileGateway implements UserProfileGateway {
  const _PreviewUserProfileGateway(this._profile);

  final UserProfile _profile;

  static const patient = UserProfile(
    userId: '1',
    role: UserRole.patient,
    phoneE164: '+251911223344',
    email: 'abebe@example.et',
    preferredLang: 'en',
    calendarPref: 'GC',
    fullName: 'Abebe Kebede',
    gender: 'Male',
    dateOfBirth: '1990-05-01',
    address: 'Addis Ababa',
    emergencyContactName: 'Sara Kebede',
    emergencyContactPhone: '+251911000000',
  );

  static const staff = UserProfile(
    userId: '2',
    role: UserRole.facilityAdmin,
    phoneE164: '+251911223344',
    email: 'hanna@example.et',
    preferredLang: 'en',
    calendarPref: 'GC',
    fullName: 'Hanna Tesfaye',
    jobTitle: 'Hospital Administrator',
    facilityName: 'Black Lion Specialized Hospital',
    facilityType: 'Public Referral Hospital',
  );

  @override
  Future<UserProfile> getMyProfile({required String accessToken}) async =>
      _profile;

  @override
  Future<UserProfile> updateMyProfile({
    required String accessToken,
    required Map<String, Object?> patch,
  }) async => _profile;

  @override
  Future<UserProfile> uploadMyAvatar({
    required String accessToken,
    required String mimeType,
    required List<int> bytes,
  }) async => _profile;
}

class _PreviewSyncGateway implements SyncGateway {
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
  }) async => const [];
}

class _PreviewReportGateway implements ReportGateway {
  @override
  Future<String> exportReport({
    required String accessToken,
    required String facilityId,
    required String format,
    String? fromDate,
    String? toDate,
  }) async => 'csv';
  @override
  Future<FacilityReportSummary> getFacilitySummary({
    required String accessToken,
    required String facilityId,
    String? fromDate,
    String? toDate,
  }) async => throw UnimplementedError();
}

class _PreviewScheduleGateway implements ScheduleGateway {
  @override
  Future<void> removeWeeklySchedule({
    required String accessToken,
    required String doctorId,
    required int dayOfWeek,
  }) async {}

  @override
  Future<void> setSlotBlocked({
    required String accessToken,
    required String doctorId,
    required String slotId,
    required bool isBlocked,
  }) async {}

  @override
  Future<bool> addScheduleException({
    required String accessToken,
    required String doctorId,
    required String exceptionDate,
    required bool isAvailable,
    String? reason,
  }) async => false;
  @override
  Future<void> saveWeeklySchedule({
    required String accessToken,
    required String doctorId,
    required int dayOfWeek,
    required String startTime,
    required String endTime,
    required int slotDurationMin,
    String? scheduleId,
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

const _directionsFacility = FacilitySummary(
  facilityId: 'f1',
  name: 'Black Lion Specialized Hospital',
  facilityType: 'Public Referral Hospital',
  city: 'Addis Ababa',
  subCity: 'Lideta',
  address: 'Churchill Avenue, Lideta Sub-City',
  approvalPolicy: 'MANUAL',
  averageRating: 4.8,
  latitude: 9.0205,
  longitude: 38.7495,
  distanceKm: 1.4,
  services: 'Cardiology, Neurology, 24/7 Emergency',
);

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
    HomeShellScreen(
      session: const AuthSession(
        accessToken: 'preview',
        refreshToken: 'preview',
        user: AuthUser(
          userId: '1',
          phoneE164: '+251911223344',
          email: 'abebe@example.et',
          role: UserRole.patient,
        ),
      ),
      discoveryGateway: _PreviewDiscoveryGateway(),
      bookingGateway: _PreviewBookingGateway(),
      checkInGateway: _PreviewCheckInGateway(),
      syncGateway: _PreviewSyncGateway(),
      cacheStore: InMemoryLocalCacheStore(),
    ),
  ),
  'home_shell_offline': () => _wrap(
    HomeShellScreen(
      session: const AuthSession(
        accessToken: 'preview',
        refreshToken: 'preview',
        user: AuthUser(
          userId: '1',
          phoneE164: '+251911223344',
          email: 'abebe@example.et',
          role: UserRole.patient,
        ),
      ),
      discoveryGateway: _PreviewDiscoveryGateway(),
      bookingGateway: _PreviewBookingGateway(),
      checkInGateway: _PreviewCheckInGateway(),
      syncGateway: _PreviewSyncGateway(),
      cacheStore: InMemoryLocalCacheStore(),
      initialSyncState: const SyncState(
        isOnline: false,
        pendingCount: 2,
        conflictMessages: ['Selected slot was booked while offline.'],
      ),
    ),
  ),
  'slot_booking': () => _wrap(
    SlotBookingScreen(
      facility: const FacilitySummary(
        facilityId: 'f1',
        name: 'Black Lion Specialized Hospital',
        facilityType: 'Public Referral Hospital',
        city: 'Addis Ababa',
        address: 'Churchill Ave',
        approvalPolicy: 'AUTO_CONFIRM',
        averageRating: 4.8,
      ),
      doctor: const DoctorSummary(
        doctorId: 'd1',
        facilityId: 'f1',
        fullName: 'Dr. Selamawit Tadesse',
        consultationFeeEtb: 500,
        spokenLanguages: 'English, Amharic',
      ),
      slots: const [
        TimeSlotItem(
          slotId: 's1',
          startTimeEat: '09:00',
          endTimeEat: '09:30',
          status: 'AVAILABLE',
        ),
        TimeSlotItem(
          slotId: 's2',
          startTimeEat: '09:30',
          endTimeEat: '10:00',
          status: 'BOOKED',
        ),
      ],
      onConfirmBooking: (_, _) {},
    ),
  ),
  'qr_ticket': () => _wrap(
    const QrTicketScreen(
      appointment: AppointmentItem(
        appointmentId: 'a1',
        referenceCode: 'MC-ABCD1234',
        doctorId: 'd1',
        facilityId: 'f1',
        appointmentDate: '2026-12-08',
        startTime: '09:00',
        endTime: '09:30',
        status: 'Confirmed',
        qrTokenHash: 'sample_hmac_hash',
      ),
    ),
  ),
  'staff_checkin': () => _wrap(
    Scaffold(
      body: SafeArea(
        child: StaffCheckInScreen(
          accessToken: 'preview',
          api: _PreviewCheckInGateway(),
        ),
      ),
    ),
  ),
  'staff_approvals': () => _wrap(
    Scaffold(
      body: SafeArea(
        child: StaffApprovalsScreen(
          accessToken: 'preview',
          api: _PreviewBookingGateway(),
          initialItems: const [
            AppointmentItem(
              appointmentId: 'a1',
              referenceCode: 'MC-11112222',
              doctorId: 'd1',
              facilityId: 'f1',
              appointmentDate: '2026-12-08',
              startTime: '09:00',
              endTime: '09:30',
              status: 'Pending',
            ),
            AppointmentItem(
              appointmentId: 'a2',
              referenceCode: 'MC-33334444',
              doctorId: 'd1',
              facilityId: 'f1',
              appointmentDate: '2026-12-08',
              startTime: '09:30',
              endTime: '10:00',
              status: 'Checked-In',
            ),
          ],
        ),
      ),
    ),
  ),
  'facility_reports': () => _wrap(
    Scaffold(
      body: SafeArea(
        child: FacilityReportsScreen(
          accessToken: 'preview',
          facilityId: 'f1',
          api: _PreviewReportGateway(),
          initialSummary: const FacilityReportSummary(
            facilityId: 'f1',
            totalBookings: 42,
            confirmedCount: 38,
            checkedInCount: 34,
            completedCount: 32,
            missedCount: 4,
            cancelledCount: 4,
            approvalRatePct: 90.5,
            checkInRatePct: 89.5,
            noShowRatePct: 10.5,
          ),
        ),
      ),
    ),
  ),
  'doctor_schedule': () => _wrap(
    Scaffold(
      body: SafeArea(
        child: DoctorScheduleScreen(
          accessToken: 'preview',
          doctorId: 'd1',
          api: _PreviewScheduleGateway(),
          bookingApi: _PreviewBookingGateway(),
        ),
      ),
    ),
  ),
  'forgot_password': () =>
      _wrap(ForgotPasswordScreen(api: _PreviewAuthGateway(), onDone: () {})),
  'accessible_patient_experience': () =>
      _wrap(const AccessiblePatientExperienceScreen()),
  'hospital_directions': () => _wrap(
    const DirectionsScreen(
      facility: _directionsFacility,
      enableMapTiles: false,
    ),
  ),
  'location_permission': () => _wrap(const LocationPermissionScreen()),
  'high_contrast_settings': () => _wrap(const HighContrastSettingsScreen()),
  'voice_assistance': () => _wrap(const VoiceAssistanceScreen()),
  'notifications_inbox': () => _wrap(
    NotificationsScreen(
      accessToken: 'preview',
      api: _PreviewNotificationGateway(),
      initialItems: const [
        NotificationItem(
          notificationId: 'n1',
          titleEn: 'Appointment confirmed',
          titleAm: 'ቀጠሮ ተረጋግጧል',
          bodyEn: 'Your visit at Black Lion Specialized Hospital is confirmed.',
          bodyAm: 'ቀጠሮዎ ተረጋግጧል።',
          isRead: false,
          createdAt: '2026-12-07T09:00:00Z',
        ),
      ],
    ),
  ),
  'welcome': () => _wrap(WelcomeScreen(onGetStarted: () {}, onLogin: () {})),
  'accessibility_settings': () => _wrap(const AccessibilitySettingsScreen()),
  'settings': () => _wrap(const SettingsScreen()),
  'edit_profile_patient': () => _wrap(
    EditProfileScreen(
      accessToken: 'preview',
      role: UserRole.patient,
      gateway: const _PreviewUserProfileGateway(
        _PreviewUserProfileGateway.patient,
      ),
    ),
  ),
  'edit_profile_staff': () => _wrap(
    EditProfileScreen(
      accessToken: 'preview',
      role: UserRole.facilityAdmin,
      gateway: const _PreviewUserProfileGateway(
        _PreviewUserProfileGateway.staff,
      ),
    ),
  ),
  'bookings_empty': () {
    final bloc = BookingBloc(api: _PreviewBookingGateway())
      ..add(const BookingLoadMyRequested('preview'));
    return BlocProvider.value(
      value: bloc,
      child: _wrap(
        Scaffold(
          body: BookingsScreen(
            onOpenTicket: (_) {},
            onCancelAppointment: (_) {},
            onRefresh: () {},
            onBookAppointment: () {},
            onBrowseFacilities: () {},
          ),
        ),
      ),
    );
  },
  'home_doctor': () => _wrap(
    HomeShellScreen(
      session: const AuthSession(
        accessToken: 'preview',
        refreshToken: 'preview',
        user: AuthUser(
          userId: '1',
          phoneE164: '+251911223344',
          email: 'doctor@example.et',
          role: UserRole.doctor,
        ),
      ),
      discoveryGateway: _PreviewDiscoveryGateway(),
      bookingGateway: _PreviewBookingGateway(),
      checkInGateway: _PreviewCheckInGateway(),
      syncGateway: _PreviewSyncGateway(),
      reportGateway: _PreviewReportGateway(),
      scheduleGateway: _PreviewScheduleGateway(),
      notificationGateway: _PreviewNotificationGateway(),
      cacheStore: InMemoryLocalCacheStore(),
    ),
  ),
  'home_facility_admin': () => _wrap(
    HomeShellScreen(
      session: const AuthSession(
        accessToken: 'preview',
        refreshToken: 'preview',
        user: AuthUser(
          userId: '1',
          phoneE164: '+251911223344',
          email: 'admin@example.et',
          role: UserRole.facilityAdmin,
        ),
      ),
      discoveryGateway: _PreviewDiscoveryGateway(),
      bookingGateway: _PreviewBookingGateway(),
      checkInGateway: _PreviewCheckInGateway(),
      syncGateway: _PreviewSyncGateway(),
      reportGateway: _PreviewReportGateway(),
      scheduleGateway: _PreviewScheduleGateway(),
      notificationGateway: _PreviewNotificationGateway(),
      cacheStore: InMemoryLocalCacheStore(),
    ),
  ),
  'home_system_admin': () => _wrap(
    HomeShellScreen(
      session: const AuthSession(
        accessToken: 'preview',
        refreshToken: 'preview',
        user: AuthUser(
          userId: '1',
          phoneE164: '+251911223344',
          email: 'system@example.et',
          role: UserRole.systemAdmin,
        ),
      ),
      discoveryGateway: _PreviewDiscoveryGateway(),
      bookingGateway: _PreviewBookingGateway(),
      checkInGateway: _PreviewCheckInGateway(),
      syncGateway: _PreviewSyncGateway(),
      reportGateway: _PreviewReportGateway(),
      scheduleGateway: _PreviewScheduleGateway(),
      notificationGateway: _PreviewNotificationGateway(),
      cacheStore: InMemoryLocalCacheStore(),
    ),
  ),
};
