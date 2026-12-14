import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mediconnect_mobile/core/l10n/app_strings.dart';
import 'package:mediconnect_mobile/core/storage/secure_token_storage.dart';
import 'package:mediconnect_mobile/design/theme.dart';
import 'package:mediconnect_mobile/features/auth/data/auth_api_client.dart';
import 'package:mediconnect_mobile/features/auth/domain/auth_models.dart';
import 'package:mediconnect_mobile/features/auth/presentation/auth_bloc.dart';
import 'package:mediconnect_mobile/features/auth/presentation/login_screen.dart';
import 'package:mediconnect_mobile/features/facility_registration/data/facility_application_api_client.dart';
import 'package:mediconnect_mobile/features/facility_registration/domain/facility_application.dart';
import 'package:mediconnect_mobile/features/facility_registration/presentation/admin_facility_application_details_screen.dart';
import 'package:mediconnect_mobile/features/facility_registration/presentation/admin_facility_applications_screen.dart';
import 'package:mediconnect_mobile/features/facility_registration/presentation/applicant_application_details_screen.dart';
import 'package:mediconnect_mobile/features/facility_registration/presentation/applicant_applications_screen.dart';
import 'package:mediconnect_mobile/features/facility_registration/presentation/facility_registration_landing_screen.dart';
import 'package:mediconnect_mobile/features/facility_registration/presentation/invitation_acceptance_screen.dart';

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

FacilityApplication _app({
  FacilityApplicationStatus status = FacilityApplicationStatus.submitted,
  String? infoRequestMessage,
}) {
  return FacilityApplication(
    applicationId: 'app1',
    applicationReference: 'MC-FAC-2026-001',
    applicantUserId: 'user1',
    facilityName: 'Selam General Hospital',
    facilityType: 'Hospital',
    licenseNumber: 'EFDA-1001',
    officialEmail: 'info@selamhospital.et',
    officialPhone: '+251911000001',
    region: 'Addis Ababa',
    city: 'Addis Ababa',
    subCity: 'Bole',
    streetAddress: 'Bole Road 12',
    services: 'Emergency outpatient care',
    departments: 'Emergency, Pediatrics',
    representativeFullName: 'Hanna Tesfaye',
    representativePhone: '+251911000002',
    representativeEmail: 'admin@selamhospital.et',
    representativeAuthorizationConfirmed: true,
    submissionConfirmed: true,
    status: status,
    infoRequestMessage: infoRequestMessage,
    submittedAt: DateTime(2026, 12, 1),
    requiredDocumentCount: 2,
    verifiedDocumentCount: 1,
    pendingDocumentCount: 1,
    createdAt: DateTime(2026, 12, 1),
    updatedAt: DateTime(2026, 12, 2),
  );
}

class _FakeFacilityGateway implements FacilityApplicationGateway {
  _FakeFacilityGateway({FacilityApplication? application})
    : application = application ?? _app();

  final FacilityApplication application;
  int verifyCalls = 0;
  int approveCalls = 0;
  int acceptCalls = 0;

  List<FacilityApplicationDocument> get _documents => [
    const FacilityApplicationDocument(
      documentId: 'doc1',
      applicationId: 'app1',
      documentType: FacilityDocumentType.operatingLicense,
      fileName: 'operating-license.pdf',
      mimeType: 'application/pdf',
      fileSize: 204800,
      isRequired: true,
      verificationStatus: DocumentVerificationStatus.verified,
    ),
    const FacilityApplicationDocument(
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
  }) async {
    approveCalls++;
    return FacilityApplicationApprovalResult(
      facilityId: 'facility1',
      invitationId: 'inv1',
      invitedEmail: 'admin@selamhospital.et',
      invitationToken: 'test-token-123',
      invitationExpiresAt: DateTime(2026, 12, 20),
    );
  }

  @override
  Future<FacilityInvitationAcceptResult> acceptInvitation({
    String? accessToken,
    required String token,
    String? fullName,
    String? title,
    String? phone,
    String? password,
  }) async {
    acceptCalls++;
    return const FacilityInvitationAcceptResult(
      userId: 'user9',
      facilityId: 'facility1',
    );
  }

  @override
  Future<FacilityApplication> createApplication({
    required String accessToken,
    required Map<String, Object?> input,
  }) async => application;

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
  }) async => application;

  @override
  Future<FacilityApplicationStats> getStats({
    required String accessToken,
  }) async => const FacilityApplicationStats(
    total: 1,
    newCount: 1,
    submitted: 1,
    pendingDocuments: 1,
  );

  @override
  Future<FacilityApplication> getMine({
    required String accessToken,
    required String applicationId,
  }) async => application;

  @override
  Future<List<FacilityApplicationAuditEntry>> listAudit({
    required String accessToken,
    String? applicationId,
    int limit = 50,
  }) async => [
    FacilityApplicationAuditEntry(
      auditId: 'a1',
      actorRole: 'PATIENT',
      action: 'APPLICATION_SUBMITTED',
      previousStatus: 'DRAFT',
      newStatus: 'SUBMITTED',
      createdAt: DateTime(2026, 12, 1),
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
  }) async => [application];

  @override
  Future<FacilityApplicationListResult> listForAdmin({
    required String accessToken,
    required FacilityApplicationAdminFilter filter,
  }) async => FacilityApplicationListResult(items: [application], total: 1);

  @override
  Future<List<FacilityInvitation>> listInvitations({
    required String accessToken,
    required String applicationId,
  }) async => const [];

  @override
  Future<FacilityApplication> reject({
    required String accessToken,
    required String applicationId,
    required String reason,
  }) async => application;

  @override
  Future<FacilityApplication> requestInfo({
    required String accessToken,
    required String applicationId,
    required String message,
    List<String> documentIds = const [],
  }) async => application;

  @override
  Future<({FacilityInvitation invitation, String invitationToken})>
  resendInvitation({
    required String accessToken,
    required String applicationId,
  }) async => (
    invitation: FacilityInvitation(
      invitationId: 'inv1',
      facilityId: 'facility1',
      applicationId: applicationId,
      invitedEmail: 'admin@selamhospital.et',
      status: 'PENDING',
      expiresAt: DateTime(2026, 12, 20),
    ),
    invitationToken: 'test-token-123',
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
  }) async => application;

  @override
  Future<FacilityApplication> submit({
    required String accessToken,
    required String applicationId,
    bool resubmit = false,
  }) async => application;

  @override
  Future<FacilityApplication> updateMine({
    required String accessToken,
    required String applicationId,
    required Map<String, Object?> patch,
  }) async => application;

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
  }) async {
    verifyCalls++;
    return _documents.first;
  }

  @override
  Future<FacilityInvitationPreview> verifyInvitationToken({
    required String token,
  }) async => FacilityInvitationPreview(
    invitationId: 'inv1',
    facilityId: 'facility1',
    invitedEmail: 'admin@selamhospital.et',
    expiresAt: DateTime(2026, 12, 20),
  );
}

Future<void> _pump(WidgetTester tester, Widget home) async {
  tester.view.physicalSize = const Size(420, 1000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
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
      child: MaterialApp(theme: AppTheme.light, home: home),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('landing offers sign-in and invitation', (
    tester,
  ) async {
    var signIns = 0;
    await _pump(
      tester,
      FacilityRegistrationLandingScreen(
        gateway: _FakeFacilityGateway(),
        onSignIn: () => signIns++,
      ),
    );

    expect(find.text('Bring your facility to MediConnect'), findsOneWidget);
    expect(find.text('Organization details'), findsOneWidget);
    expect(find.text('Create an account'), findsNothing);
    await tester.tap(find.text('Sign in to apply'));
    await tester.pump();
    expect(signIns, 1);

    await tester.scrollUntilVisible(
      find.text('Accept a facility administrator invitation'),
      200,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Accept a facility administrator invitation'));
    await tester.pumpAndSettle();
    expect(find.byType(InvitationAcceptanceScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('signed-in landing continues to applicant applications', (
    tester,
  ) async {
    await _pump(
      tester,
      FacilityRegistrationLandingScreen(
        accessToken: 'token',
        gateway: _FakeFacilityGateway(),
      ),
    );
    await tester.ensureVisible(find.text('Continue to my applications'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue to my applications'));
    await tester.pumpAndSettle();
    expect(find.byType(ApplicantApplicationsScreen), findsOneWidget);
    expect(find.text('Selam General Hospital'), findsOneWidget);
    expect(find.text('MC-FAC-2026-001'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('applicant details show facility and document sections', (
    tester,
  ) async {
    await _pump(
      tester,
      ApplicantApplicationDetailsScreen(
        accessToken: 'token',
        gateway: _FakeFacilityGateway(),
        applicationId: 'app1',
      ),
    );
    expect(find.text('Selam General Hospital'), findsOneWidget);
    expect(find.text('Submitted'), findsWidgets);
    await tester.scrollUntilVisible(find.text('Supporting documents'), 300);
    await tester.pumpAndSettle();
    expect(find.text('operating-license.pdf'), findsOneWidget);
    expect(find.text('Verified'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('additional-info application shows message and resubmit', (
    tester,
  ) async {
    await _pump(
      tester,
      ApplicantApplicationDetailsScreen(
        accessToken: 'token',
        gateway: _FakeFacilityGateway(
          application: _app(
            status: FacilityApplicationStatus.additionalInfoRequired,
            infoRequestMessage: 'Please upload a clearer license scan.',
          ),
        ),
        applicationId: 'app1',
      ),
    );
    expect(find.text('Please upload a clearer license scan.'), findsOneWidget);
    expect(find.text('Resubmit'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('admin list opens details and approval shows invitation code', (
    tester,
  ) async {
    final gateway = _FakeFacilityGateway();
    await _pump(
      tester,
      AdminFacilityApplicationsScreen(accessToken: 'admin', gateway: gateway),
    );
    expect(find.text('Facility applications'), findsOneWidget);
    expect(find.text('Selam General Hospital'), findsOneWidget);
    expect(find.text('1 of 2 required documents verified'), findsOneWidget);

    await tester.tap(find.text('Selam General Hospital'));
    await tester.pumpAndSettle();
    expect(find.byType(AdminFacilityApplicationDetailsScreen), findsOneWidget);
    expect(find.widgetWithText(OutlinedButton, 'Start review'), findsOneWidget);

    await tester.ensureVisible(find.widgetWithText(FilledButton, 'Approve'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Approve'));
    await tester.pumpAndSettle();
    final dialogApprove = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.widgetWithText(FilledButton, 'Approve'),
    );
    expect(dialogApprove, findsOneWidget);
    await tester.tap(dialogApprove);
    await tester.pumpAndSettle();

    expect(gateway.approveCalls, 1);
    expect(find.textContaining('test-token-123'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Done'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('admin can record a document verification decision', (
    tester,
  ) async {
    final gateway = _FakeFacilityGateway();
    await _pump(
      tester,
      AdminFacilityApplicationDetailsScreen(
        accessToken: 'admin',
        gateway: gateway,
        applicationId: 'app1',
      ),
    );
    for (var i = 0; i < 15; i++) {
      if (find
          .widgetWithText(OutlinedButton, 'Record verification')
          .evaluate()
          .isNotEmpty) {
        break;
      }
      await tester.drag(find.byType(ListView), const Offset(0, -300));
      await tester.pumpAndSettle();
    }
    await tester.ensureVisible(
      find.widgetWithText(OutlinedButton, 'Record verification').first,
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.widgetWithText(OutlinedButton, 'Record verification').first,
    );
    await tester.pumpAndSettle();
    expect(find.text('Verify document'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Save verification'));
    await tester.pumpAndSettle();
    expect(gateway.verifyCalls, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('invitation signup accepts after token verification', (
    tester,
  ) async {
    final gateway = _FakeFacilityGateway();
    await _pump(tester, InvitationAcceptanceScreen(gateway: gateway));
    await tester.enterText(
      find.widgetWithText(TextField, 'Invitation code'),
      'test-token-123',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Verify code'));
    await tester.pumpAndSettle();
    expect(find.text('admin@selamhospital.et'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextField, 'Full name'),
      'Hanna Tesfaye',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Phone number'),
      '+251911000002',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Password'),
      'password123',
    );
    await tester.ensureVisible(
      find.text('Create account and accept invitation'),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Create account and accept invitation'));
    await tester.pumpAndSettle();
    expect(gateway.acceptCalls, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('login exposes the register-facility entry point', (
    tester,
  ) async {
    var taps = 0;
    await _pump(
      tester,
      LoginScreen(onCreateAccount: () {}, onRegisterFacility: () => taps++),
    );
    await tester.ensureVisible(find.text('Register a healthcare facility'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Register a healthcare facility'));
    await tester.pump();
    expect(taps, 1);
    expect(tester.takeException(), isNull);
  });
}
