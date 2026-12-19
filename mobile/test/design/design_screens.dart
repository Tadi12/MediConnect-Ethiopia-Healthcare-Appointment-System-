import 'dart:convert';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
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
import 'package:mediconnect_mobile/features/auth/presentation/applicant_registration_screen.dart';
import 'package:mediconnect_mobile/features/auth/presentation/welcome_screen.dart';
import 'package:mediconnect_mobile/features/auth/presentation/accessibility_settings_screen.dart';
import 'package:mediconnect_mobile/features/auth/presentation/settings_screen.dart';
import 'package:mediconnect_mobile/features/auth/data/user_profile_api_client.dart';
import 'package:mediconnect_mobile/features/auth/domain/user_profile.dart';
import 'package:mediconnect_mobile/features/auth/presentation/edit_profile_screen.dart';
import 'package:mediconnect_mobile/features/booking/data/booking_api_client.dart';
import 'package:mediconnect_mobile/features/booking/data/payment_api_client.dart';
import 'package:mediconnect_mobile/features/booking/presentation/payment_screen.dart';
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
import 'package:mediconnect_mobile/features/discovery/presentation/system_admin_facilities_screen.dart';
import 'package:mediconnect_mobile/features/discovery/presentation/system_admin_facility_details_screen.dart';
import 'package:mediconnect_mobile/features/facility_registration/data/facility_application_api_client.dart';
import 'package:mediconnect_mobile/features/facility_registration/domain/facility_application.dart';
import 'package:mediconnect_mobile/features/facility_registration/presentation/admin_facility_application_details_screen.dart';
import 'package:mediconnect_mobile/features/facility_registration/presentation/admin_facility_applications_screen.dart';
import 'package:mediconnect_mobile/features/facility_registration/presentation/applicant_application_details_screen.dart';
import 'package:mediconnect_mobile/features/facility_registration/presentation/applicant_applications_screen.dart';
import 'package:mediconnect_mobile/features/facility_registration/presentation/facility_registration_landing_screen.dart';
import 'package:mediconnect_mobile/features/facility_registration/presentation/facility_registration_screen.dart';
import 'package:mediconnect_mobile/features/facility_registration/presentation/invitation_acceptance_screen.dart';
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
    String? dependentId,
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
  Future<void> requestReschedule({
    required String accessToken,
    required String appointmentId,
    required String newSlotId,
  }) async => throw UnimplementedError();

  @override
  Future<List<RescheduleRequestItem>> listPendingRescheduleRequestsForDoctor({
    required String accessToken,
  }) async => const [];

  @override
  Future<void> approveRescheduleRequest({
    required String accessToken,
    required String requestId,
  }) async => throw UnimplementedError();

  @override
  Future<void> rejectRescheduleRequest({
    required String accessToken,
    required String requestId,
    required String rejectionReason,
  }) async => throw UnimplementedError();
  @override
  Future<WaitlistEntryItem> joinWaitlist({
    required String accessToken,
    required String doctorId,
    required String facilityId,
    String visitType = 'INITIAL',
    String? reasonForVisit,
    String? dependentId,
  }) async => throw UnimplementedError();
  @override
  Future<List<WaitlistEntryItem>> getMyWaitlist({
    required String accessToken,
  }) async => const [];
  @override
  Future<AppointmentItem?> acceptWaitlistOffer({
    required String accessToken,
    required String waitlistId,
  }) async => throw UnimplementedError();
  @override
  Future<WaitlistEntryItem> declineWaitlistOffer({
    required String accessToken,
    required String waitlistId,
  }) async => throw UnimplementedError();
  @override
  Future<WaitlistEntryItem> leaveWaitlist({
    required String accessToken,
    required String waitlistId,
  }) async => throw UnimplementedError();
  @override
  Future<List<DependentItem>> getMyDependents({
    required String accessToken,
  }) async => const [];
  @override
  Future<DependentItem> createDependent({
    required String accessToken,
    required String fullName,
    required String dateOfBirth,
    required String relationship,
    String? gender,
  }) async => throw UnimplementedError();
  @override
  Future<void> deleteDependent({
    required String accessToken,
    required String dependentId,
  }) async => throw UnimplementedError();
  @override
  Future<QueueStatusItem> getQueueStatus({
    required String accessToken,
    required String appointmentId,
  }) async => throw UnimplementedError();

  @override
  Future<void> submitReview({
    required String accessToken,
    required String appointmentId,
    required int rating,
    String? comment,
  }) async {}
}

class _PreviewPaymentGateway implements PaymentGateway {
  @override
  Future<PaymentItem> initiatePayment({
    required String accessToken,
    required String appointmentId,
    required String provider,
  }) async => PaymentItem(
    paymentId: 'p1',
    appointmentId: appointmentId,
    provider: 'MOCK',
    amountEtb: 500,
    status: 'PENDING',
    providerRef: 'mock_ref_1',
    checkoutUrl: 'https://mock-pay.example/checkout/mock_ref_1',
  );

  @override
  Future<PaymentItem?> getPaymentStatus({
    required String accessToken,
    required String appointmentId,
  }) async => PaymentItem(
    paymentId: 'p1',
    appointmentId: appointmentId,
    provider: 'MOCK',
    amountEtb: 500,
    status: 'PENDING',
    providerRef: 'mock_ref_1',
  );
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
  Future<ReportExportFile> exportReportFile({
    required String accessToken,
    required String facilityId,
    required String format,
    String? fromDate,
    String? toDate,
  }) async => throw UnimplementedError();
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

class _PreviewFacilityApplicationGateway implements FacilityApplicationGateway {
  final FacilityApplication _application = FacilityApplication(
    applicationId: 'app1',
    applicationReference: 'MC-FAC-2026-001',
    applicantUserId: 'user1',
    facilityName: 'Selam General Hospital',
    facilityNameAmharic: 'ሰላም አጠቃላይ ሆስፒታል',
    facilityType: 'Hospital',
    description: 'General hospital serving Addis Ababa residents.',
    registrationNumber: 'REG-1001',
    licenseNumber: 'EFDA-1001',
    licenseIssuingAuthority: 'EFDA',
    yearEstablished: 2012,
    officialEmail: 'info@selamhospital.et',
    officialPhone: '+251911000001',
    region: 'Addis Ababa',
    city: 'Addis Ababa',
    subCity: 'Bole',
    streetAddress: 'Bole Road 12',
    services: 'Emergency, outpatient, inpatient care',
    specialties: 'Internal medicine, pediatrics',
    departments: 'Emergency, Pediatrics, Internal Medicine',
    operatingHours: 'Open 24 hours',
    emergencyServices: true,
    representativeFullName: 'Hanna Tesfaye',
    representativeTitle: 'Hospital Administrator',
    representativePhone: '+251911000002',
    representativeEmail: 'admin@selamhospital.et',
    representativeAuthorizationConfirmed: true,
    submissionConfirmed: true,
    status: FacilityApplicationStatus.submitted,
    submittedAt: DateTime(2026, 12, 1),
    requiredDocumentCount: 2,
    verifiedDocumentCount: 1,
    pendingDocumentCount: 1,
    createdAt: DateTime(2026, 12, 1),
    updatedAt: DateTime(2026, 12, 2),
  );

  final FacilityApplication _approved = FacilityApplication(
    applicationId: 'app2',
    applicationReference: 'MC-FAC-2026-002',
    applicantUserId: 'user2',
    facilityId: 'f-approved',
    facilityName: 'Tikur Anbessa Clinic',
    facilityType: 'Clinic',
    licenseNumber: 'EFDA-2002',
    officialEmail: 'info@tikurclinic.et',
    officialPhone: '+251911000003',
    region: 'Addis Ababa',
    city: 'Addis Ababa',
    representativeFullName: 'Abebe Kebede',
    representativeEmail: 'admin@tikurclinic.et',
    status: FacilityApplicationStatus.approved,
    submittedAt: DateTime(2026, 11, 20),
    requiredDocumentCount: 2,
    verifiedDocumentCount: 2,
    pendingDocumentCount: 0,
    createdAt: DateTime(2026, 11, 20),
    updatedAt: DateTime(2026, 11, 25),
  );

  List<FacilityApplicationDocument> get _documents => [
    FacilityApplicationDocument(
      documentId: 'doc1',
      applicationId: 'app1',
      documentType: FacilityDocumentType.operatingLicense,
      fileName: 'operating-license.pdf',
      mimeType: 'application/pdf',
      fileSize: 204800,
      isRequired: true,
      verificationStatus: DocumentVerificationStatus.verified,
      verifiedAt: DateTime(2026, 12, 2),
    ),
    FacilityApplicationDocument(
      documentId: 'doc2',
      applicationId: 'app1',
      documentType: FacilityDocumentType.registrationCertificate,
      fileName: 'registration-certificate.pdf',
      mimeType: 'application/pdf',
      fileSize: 153600,
      isRequired: true,
    ),
  ];

  @override
  Future<FacilityApplicationApprovalResult> approve({
    required String accessToken,
    required String applicationId,
  }) async => FacilityApplicationApprovalResult(
    facilityId: 'f-approved',
    invitationId: 'inv1',
    invitedEmail: 'admin@selamhospital.et',
    invitationToken: 'preview-invitation-token',
    invitationExpiresAt: DateTime(2026, 12, 20),
  );

  @override
  Future<FacilityInvitationAcceptResult> acceptInvitation({
    String? accessToken,
    required String token,
    String? fullName,
    String? title,
    String? phone,
    String? password,
  }) async => const FacilityInvitationAcceptResult(
    userId: 'user9',
    facilityId: 'f-approved',
  );

  @override
  Future<FacilityApplication> createApplication({
    required String accessToken,
    required Map<String, Object?> input,
  }) async => _application;

  @override
  Future<Uint8List> downloadDocument({
    required String accessToken,
    required String applicationId,
    required String documentId,
    bool admin = false,
  }) async => Uint8List.fromList(const []);

  @override
  Future<FacilityApplication> getForAdmin({
    required String accessToken,
    required String applicationId,
  }) async => applicationId == 'app2' ? _approved : _application;

  @override
  Future<FacilityApplicationStats> getStats({
    required String accessToken,
  }) async => const FacilityApplicationStats(
    total: 8,
    newCount: 2,
    submitted: 3,
    underReview: 2,
    infoRequired: 1,
    approved: 1,
    rejected: 1,
    pendingDocuments: 4,
  );

  @override
  Future<FacilityApplication> getMine({
    required String accessToken,
    required String applicationId,
  }) async => _application;

  @override
  Future<List<FacilityApplicationAuditEntry>> listAudit({
    required String accessToken,
    String? applicationId,
    int limit = 50,
  }) async => [
    FacilityApplicationAuditEntry(
      auditId: 'a1',
      actorRole: 'SYSTEM_ADMIN',
      action: 'APPLICATION_SUBMITTED',
      previousStatus: 'DRAFT',
      newStatus: 'SUBMITTED',
      createdAt: DateTime(2026, 12, 1),
    ),
    FacilityApplicationAuditEntry(
      auditId: 'a2',
      actorRole: 'SYSTEM_ADMIN',
      action: 'REVIEW_STARTED',
      previousStatus: 'SUBMITTED',
      newStatus: 'UNDER_REVIEW',
      createdAt: DateTime(2026, 12, 2),
    ),
  ];

  @override
  Future<List<FacilityApplicationDocument>> listDocuments({
    required String accessToken,
    required String applicationId,
    bool admin = false,
    bool currentOnly = true,
  }) async => _documents;

  @override
  Future<List<FacilityApplication>> listMine({
    required String accessToken,
  }) async => [_application, _approved];

  @override
  Future<FacilityApplicationListResult> listForAdmin({
    required String accessToken,
    required FacilityApplicationAdminFilter filter,
  }) async =>
      FacilityApplicationListResult(items: [_application, _approved], total: 2);

  @override
  Future<List<FacilityInvitation>> listInvitations({
    required String accessToken,
    required String applicationId,
  }) async => [
    FacilityInvitation(
      invitationId: 'inv1',
      facilityId: 'f-approved',
      applicationId: applicationId,
      invitedEmail: 'admin@selamhospital.et',
      status: 'PENDING',
      expiresAt: DateTime(2026, 12, 20),
      createdAt: DateTime(2026, 12, 13),
    ),
  ];

  @override
  Future<FacilityApplication> reject({
    required String accessToken,
    required String applicationId,
    required String reason,
  }) async => _application;

  @override
  Future<FacilityApplication> requestInfo({
    required String accessToken,
    required String applicationId,
    required String message,
    List<String> documentIds = const [],
  }) async => _application;

  @override
  Future<({FacilityInvitation invitation, String invitationToken})>
  resendInvitation({
    required String accessToken,
    required String applicationId,
  }) async => (
    invitation: FacilityInvitation(
      invitationId: 'inv2',
      facilityId: 'f-approved',
      applicationId: applicationId,
      invitedEmail: 'admin@selamhospital.et',
      status: 'PENDING',
      expiresAt: DateTime(2026, 12, 20),
    ),
    invitationToken: 'preview-resend-token',
  );

  @override
  Future<void> revokeInvitation({
    required String accessToken,
    required String applicationId,
    required String invitationId,
  }) async {}

  @override
  Future<FacilityApplication> startReview({
    required String accessToken,
    required String applicationId,
  }) async => _application;

  @override
  Future<FacilityApplication> submit({
    required String accessToken,
    required String applicationId,
    bool resubmit = false,
  }) async => _application;

  @override
  Future<FacilityApplication> updateMine({
    required String accessToken,
    required String applicationId,
    required Map<String, Object?> patch,
  }) async => _application;

  @override
  Future<FacilityApplicationDocument> uploadDocument({
    required String accessToken,
    required String applicationId,
    required FacilityDocumentType documentType,
    required String fileName,
    required String mimeType,
    required List<int> bytes,
  }) async => _documents.first;

  @override
  Future<FacilityApplicationDocument> verifyDocument({
    required String accessToken,
    required String applicationId,
    required String documentId,
    required DocumentVerificationStatus status,
    String? notes,
  }) async => _documents.first;

  @override
  Future<FacilityInvitationPreview> verifyInvitationToken({
    required String token,
  }) async => FacilityInvitationPreview(
    invitationId: 'inv1',
    facilityId: 'f-approved',
    invitedEmail: 'admin@selamhospital.et',
    expiresAt: DateTime(2026, 12, 20),
  );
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

final _previewAdminFacilitiesBody = jsonEncode({
  'items': [
    {
      'facilityId': 'f1',
      'name': 'Black Lion Specialized Hospital',
      'facilityType': 'Public Referral Hospital',
      'city': 'Addis Ababa',
      'subCity': 'Lideta',
      'address': 'Churchill Avenue, Lideta Sub-City',
      'region': 'Addis Ababa',
      'verificationStatus': 'PENDING',
      'isActive': true,
      'doctorCount': 42,
    },
    {
      'facilityId': 'f2',
      'name':
          'Selam General Hospital Internationalization-considerations wing',
      'facilityType': 'General Hospital',
      'city': 'Bahir Dar',
      'subCity': 'Bahir Dar Zuria',
      'address': 'Main Road Near Lake Tana Shore',
      'region': 'Amhara',
      'verificationStatus': 'VERIFIED',
      'isActive': true,
      'doctorCount': 18,
    },
    {
      'facilityId': 'f3',
      'name': 'Hawassa Teaching and Referral Comprehensive Clinic',
      'facilityType': 'Specialized Clinic',
      'city': 'Hawassa',
      'address': 'Lake Awassa Ring Road',
      'region': 'Sidama',
      'verificationStatus': 'SUSPENDED',
      'isActive': false,
      'doctorCount': 7,
    },
  ],
});

final _previewAdminFacilityDetailsBody = jsonEncode({
  'facility': {
    'facilityId': 'f1',
    'name': 'Black Lion Specialized Hospital',
    'facilityType': 'Public Referral Hospital',
    'city': 'Addis Ababa',
    'subCity': 'Lideta',
    'address': 'Churchill Avenue, Lideta Sub-City',
    'region': 'Addis Ababa',
    'verificationStatus': 'PENDING',
    'isActive': true,
    'efdaLicenseNumber': 'EFDA-123456',
    'operatingHours': 'Mon–Sat 08:00–18:00',
  },
  'activeDoctorCount': 42,
  'activeDepartmentCount': 6,
  'receptionDeskCount': 3,
  'monthlyVisits': 512,
  'monthlyBookings': 640,
  'approvalRatePct': 89.4,
  'facilityAdmin': {
    'fullName': 'Hanna Tesfaye',
    'title': 'Facility Administrator',
    'email': 'hanna@blacklion.et',
  },
});

final _previewAdminFacilityDepartmentsBody = jsonEncode({
  'items': [
    {
      'name': 'Internal Medicine Internationalization-considerations unit',
      'isActive': true,
      'doctorCount': 12,
      'dailySlots': 96,
    },
    {'name': 'Radiology', 'isActive': false, 'doctorCount': 3, 'dailySlots': 0},
  ],
});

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
  'applicant_register_idle': () =>
      _wrap(ApplicantRegistrationScreen(onBackToLogin: () {})),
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
  'patient_profile': () => _wrap(
    HomeShellScreen(
      session: const AuthSession(
        accessToken: 'preview',
        refreshToken: 'preview',
        user: AuthUser(
          userId: '1',
          phoneE164: '+251955665543',
          email: 'abebe@example.et',
          role: UserRole.patient,
        ),
      ),
      discoveryGateway: _PreviewDiscoveryGateway(),
      bookingGateway: _PreviewBookingGateway(),
      checkInGateway: _PreviewCheckInGateway(),
      syncGateway: _PreviewSyncGateway(),
      userProfileGateway: const _PreviewUserProfileGateway(
        _PreviewUserProfileGateway.patient,
      ),
      cacheStore: InMemoryLocalCacheStore(),
      initialIndex: 2,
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
  'payment_deposit': () => _wrap(
    PaymentScreen(
      accessToken: 'preview',
      appointmentId: 'a1',
      amountEtb: 500,
      referenceCode: 'MC-ABCD1234',
      api: _PreviewPaymentGateway(),
      openExternalUrl: (_) async => true,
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
      facilityApplicationGateway: _PreviewFacilityApplicationGateway(),
      cacheStore: InMemoryLocalCacheStore(),
    ),
  ),
  'home_applier': () => _wrap(
    HomeShellScreen(
      session: const AuthSession(
        accessToken: 'preview',
        refreshToken: 'preview',
        user: AuthUser(
          userId: '1',
          phoneE164: null,
          email: 'applier@example.et',
          role: UserRole.applier,
        ),
      ),
      discoveryGateway: _PreviewDiscoveryGateway(),
      bookingGateway: _PreviewBookingGateway(),
      checkInGateway: _PreviewCheckInGateway(),
      syncGateway: _PreviewSyncGateway(),
      reportGateway: _PreviewReportGateway(),
      scheduleGateway: _PreviewScheduleGateway(),
      notificationGateway: _PreviewNotificationGateway(),
      userProfileGateway: const _PreviewUserProfileGateway(
        UserProfile(
          userId: '1',
          role: UserRole.applier,
          phoneE164: null,
          email: 'applier@example.et',
          preferredLang: 'en',
          calendarPref: 'GC',
          fullName: 'Selam Applier',
        ),
      ),
      facilityApplicationGateway: _PreviewFacilityApplicationGateway(),
      cacheStore: InMemoryLocalCacheStore(),
    ),
  ),
  'facility_registration_landing': () => _wrap(
    FacilityRegistrationLandingScreen(
      gateway: _PreviewFacilityApplicationGateway(),
      onSignIn: () {},
      onCreateAccount: () {},
    ),
  ),
  'facility_applications_mine': () => _wrap(
    ApplicantApplicationsScreen(
      accessToken: 'preview',
      gateway: _PreviewFacilityApplicationGateway(),
    ),
  ),
  'facility_application_details': () => _wrap(
    ApplicantApplicationDetailsScreen(
      accessToken: 'preview',
      gateway: _PreviewFacilityApplicationGateway(),
      applicationId: 'app1',
    ),
  ),
  'facility_registration_form': () => _wrap(
    FacilityRegistrationScreen(
      accessToken: 'preview',
      gateway: _PreviewFacilityApplicationGateway(),
    ),
  ),
  'admin_facility_applications': () => _wrap(
    AdminFacilityApplicationsScreen(
      accessToken: 'preview',
      gateway: _PreviewFacilityApplicationGateway(),
    ),
  ),
  'admin_facility_application_details': () => _wrap(
    AdminFacilityApplicationDetailsScreen(
      accessToken: 'preview',
      gateway: _PreviewFacilityApplicationGateway(),
      applicationId: 'app1',
    ),
  ),
  'system_admin_facilities': () => _wrap(
    Scaffold(
      body: SafeArea(
        child: SystemAdminFacilitiesScreen(
          accessToken: 'preview',
          baseUrl: 'http://preview.local',
          client: MockClient(
            (request) async => http.Response(
              _previewAdminFacilitiesBody,
              200,
              headers: {'Content-Type': 'application/json'},
            ),
          ),
        ),
      ),
    ),
  ),
  'system_admin_facility_details': () => _wrap(
    Scaffold(
      body: SafeArea(
        child: SystemAdminFacilityDetailsScreen(
          accessToken: 'preview',
          facilityId: 'f1',
          baseUrl: 'http://preview.local',
          client: MockClient((request) async => http.Response(
            request.url.path.endsWith('/departments')
                ? _previewAdminFacilityDepartmentsBody
                : _previewAdminFacilityDetailsBody,
            200,
            headers: {'Content-Type': 'application/json'},
          )),
        ),
      ),
    ),
  ),
  'invitation_acceptance': () => _wrap(
    InvitationAcceptanceScreen(gateway: _PreviewFacilityApplicationGateway()),
  ),
};
