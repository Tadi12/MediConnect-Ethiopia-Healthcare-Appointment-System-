import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mediconnect_mobile/core/l10n/app_strings.dart';
import 'package:mediconnect_mobile/design/theme.dart';
import 'package:mediconnect_mobile/features/booking/data/booking_api_client.dart';
import 'package:mediconnect_mobile/features/booking/domain/booking_models.dart';
import 'package:mediconnect_mobile/features/booking/presentation/booking_bloc.dart';
import 'package:mediconnect_mobile/features/booking/presentation/qr_ticket_screen.dart';
import 'package:mediconnect_mobile/features/discovery/data/discovery_api_client.dart';
import 'package:mediconnect_mobile/features/discovery/domain/discovery_models.dart';
import 'package:mediconnect_mobile/features/discovery/presentation/discovery_bloc.dart';
import 'package:qr_flutter/qr_flutter.dart';

class _FakeDiscoveryApi implements DiscoveryGateway {
  @override
  Future<List<FacilitySummary>> listFacilities({String? query}) async => const [
    FacilitySummary(
      facilityId: 'f1',
      name: 'St. Paul Hospital',
      facilityType: 'Public Hospital',
      city: 'Addis Ababa',
      address: 'Gullele',
      approvalPolicy: 'AUTO_CONFIRM',
      averageRating: 4.5,
    ),
  ];

  @override
  Future<List<DoctorSummary>> listDoctors({
    String? facilityId,
    String? query,
  }) async => const [
    DoctorSummary(
      doctorId: 'd1',
      facilityId: 'f1',
      fullName: 'Dr. Dawit Bekele',
      consultationFeeEtb: 400,
      spokenLanguages: 'English, Amharic',
    ),
  ];
}

class _FakeBookingApi implements BookingGateway {
  @override
  Future<AppointmentItem> cancelAppointment({
    required String accessToken,
    required String appointmentId,
  }) async {
    return AppointmentItem(
      appointmentId: appointmentId,
      referenceCode: 'MC-11112222',
      doctorId: 'd1',
      facilityId: 'f1',
      appointmentDate: '2026-12-09',
      startTime: '10:00',
      endTime: '10:30',
      status: 'Cancelled',
    );
  }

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
  }) async {
    throw UnimplementedError();
  }

  @override
  Future<List<TimeSlotItem>> getDoctorSlots({
    required String accessToken,
    required String doctorId,
    required String dateYmd,
  }) async => const [];

  @override
  Future<List<AppointmentItem>> getMyAppointments({
    required String accessToken,
  }) async => const [
    AppointmentItem(
      appointmentId: 'a1',
      referenceCode: 'MC-11112222',
      doctorId: 'd1',
      facilityId: 'f1',
      appointmentDate: '2026-12-09',
      startTime: '10:00',
      endTime: '10:30',
      status: 'Confirmed',
      qrTokenHash: 'hmac_abc',
    ),
  ];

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
  Future<void> submitReview({
    required String accessToken,
    required String appointmentId,
    required int rating,
    String? comment,
  }) async {}

  @override
  Future<WaitlistEntryItem> joinWaitlist({
    required String accessToken,
    required String doctorId,
    required String facilityId,
    String visitType = 'INITIAL',
    String? reasonForVisit,
  }) async => throw UnimplementedError();

  @override
  Future<List<WaitlistEntryItem>> getMyWaitlist({
    required String accessToken,
  }) async => const [];

  @override
  Future<AppointmentItem?> acceptWaitlistOffer({
    required String accessToken,
    required String waitlistId,
  }) async => null;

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
  }) async {}

  @override
  Future<QueueStatusItem> getQueueStatus({
    required String accessToken,
    required String appointmentId,
  }) async => throw UnimplementedError();
}

void main() {
  test('DiscoveryBloc loads facilities and affiliated doctors', () async {
    final bloc = DiscoveryBloc(api: _FakeDiscoveryApi());
    bloc.add(const DiscoveryLoadRequested());
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(bloc.state, isA<DiscoveryLoaded>());
    final loaded = bloc.state as DiscoveryLoaded;
    expect(loaded.facilities.length, 1);

    bloc.add(DiscoveryDoctorsRequested(facility: loaded.facilities.first));
    await Future<void>.delayed(const Duration(milliseconds: 20));
    final withDocs = bloc.state as DiscoveryLoaded;
    expect(withDocs.doctors.length, 1);
    await bloc.close();
  });

  test('BookingBloc loads appointments and cancels appointment', () async {
    final bloc = BookingBloc(api: _FakeBookingApi());
    bloc.add(const BookingLoadMyRequested('token'));
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(bloc.state, isA<BookingLoaded>());
    expect(
      (bloc.state as BookingLoaded).appointments.first.status,
      'Confirmed',
    );

    bloc.add(
      const BookingCancelRequested(accessToken: 'token', appointmentId: 'a1'),
    );
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(
      (bloc.state as BookingLoaded).appointments.first.status,
      'Cancelled',
    );
    await bloc.close();
  });

  testWidgets('QrTicketScreen renders QrImageView and reference code', (
    tester,
  ) async {
    await tester.pumpWidget(
      BlocProvider(
        create: (_) => AppSettingsCubit(),
        child: MaterialApp(
          theme: AppTheme.light,
          home: const QrTicketScreen(
            appointment: AppointmentItem(
              appointmentId: 'a1',
              referenceCode: 'MC-99887766',
              doctorId: 'd1',
              facilityId: 'f1',
              appointmentDate: '2026-12-09',
              startTime: '10:00',
              endTime: '10:30',
              status: 'Confirmed',
              qrTokenHash: 'hmac_xyz',
            ),
          ),
        ),
      ),
    );
    expect(find.text('MC-99887766'), findsOneWidget);
    expect(find.byType(QrImageView), findsOneWidget);
  });
}
