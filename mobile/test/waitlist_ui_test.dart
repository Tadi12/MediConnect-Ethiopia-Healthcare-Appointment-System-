import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mediconnect_mobile/core/l10n/app_strings.dart';
import 'package:mediconnect_mobile/design/theme.dart';
import 'package:mediconnect_mobile/features/booking/data/booking_api_client.dart';
import 'package:mediconnect_mobile/features/booking/domain/booking_models.dart';
import 'package:mediconnect_mobile/features/booking/presentation/booking_bloc.dart';
import 'package:mediconnect_mobile/features/booking/presentation/bookings_screen.dart';
import 'package:mediconnect_mobile/features/booking/presentation/slot_booking_screen.dart';
import 'package:mediconnect_mobile/features/discovery/domain/discovery_models.dart';

class FakeWaitlistBookingGateway implements BookingGateway {
  FakeWaitlistBookingGateway({
    this.appointments = const [],
    this.waitlist = const [],
  });

  final List<AppointmentItem> appointments;
  final List<WaitlistEntryItem> waitlist;
  String? acceptedId;
  String? declinedId;
  String? leftId;

  @override
  Future<List<AppointmentItem>> getMyAppointments({
    required String accessToken,
  }) async => appointments;

  @override
  Future<List<WaitlistEntryItem>> getMyWaitlist({
    required String accessToken,
  }) async => waitlist;

  @override
  Future<AppointmentItem?> acceptWaitlistOffer({
    required String accessToken,
    required String waitlistId,
  }) async {
    acceptedId = waitlistId;
    return null;
  }

  @override
  Future<WaitlistEntryItem> declineWaitlistOffer({
    required String accessToken,
    required String waitlistId,
  }) async {
    declinedId = waitlistId;
    return WaitlistEntryItem(
      waitlistId: waitlistId,
      doctorId: 'doc-1',
      facilityId: 'fac-1',
      patientId: 'pat-1',
      status: 'Declined',
    );
  }

  @override
  Future<WaitlistEntryItem> leaveWaitlist({
    required String accessToken,
    required String waitlistId,
  }) async {
    leftId = waitlistId;
    return WaitlistEntryItem(
      waitlistId: waitlistId,
      doctorId: 'doc-1',
      facilityId: 'fac-1',
      patientId: 'pat-1',
      status: 'Cancelled',
    );
  }

  @override
  Future<WaitlistEntryItem> joinWaitlist({
    required String accessToken,
    required String doctorId,
    required String facilityId,
    String visitType = 'INITIAL',
    String? reasonForVisit,
  }) async => throw UnimplementedError();

  @override
  Future<AppointmentItem> cancelAppointment({
    required String accessToken,
    required String appointmentId,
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
  }) async => throw UnimplementedError();
}

void main() {
  testWidgets('SlotBookingScreen shows Join Waitlist when no slots available', (
    tester,
  ) async {
    String? joinedReason;

    const facility = FacilitySummary(
      facilityId: 'fac-1',
      name: 'Black Lion Hospital',
      facilityType: 'REFERRAL_HOSPITAL',
      city: 'Addis Ababa',
      subCity: 'Lideta',
      address: 'Churchill Ave',
      approvalPolicy: 'MANUAL',
      averageRating: 4.5,
    );
    const doctor = DoctorSummary(
      doctorId: 'doc-1',
      facilityId: 'fac-1',
      fullName: 'Dr. Selam Tadesse',
      spokenLanguages: 'Amharic, English',
      consultationFeeEtb: 450,
    );

    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [BlocProvider(create: (_) => AppSettingsCubit())],
        child: MaterialApp(
          theme: AppTheme.light,
          home: SlotBookingScreen(
            facility: facility,
            doctor: doctor,
            slots: const [],
            onConfirmBooking: (_, _) {},
            onJoinWaitlist: (reason) async {
              joinedReason = reason;
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('No slots available'), findsOneWidget);
    expect(find.text('Join Waitlist'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Follow-up check');
    await tester.tap(find.text('Join Waitlist'));
    await tester.pumpAndSettle();

    expect(joinedReason, 'Follow-up check');
    expect(
      find.text(
        'You are on the waitlist. We will notify you when a slot opens.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('BookingsScreen renders waitlist offers with countdown and actions', (
    tester,
  ) async {
    final gateway = FakeWaitlistBookingGateway(
      waitlist: [
        WaitlistEntryItem(
          waitlistId: 'wl-offer',
          doctorId: 'doc-1',
          facilityId: 'fac-1',
          patientId: 'pat-1',
          status: 'Offered',
          doctorName: 'Dr. Selam Tadesse',
          facilityName: 'Black Lion Hospital',
          slotStartUtc: DateTime.utc(2026, 12, 18, 7, 0),
          slotEndUtc: DateTime.utc(2026, 12, 18, 7, 30),
          offerExpiresAt: DateTime.now().toUtc().add(
            const Duration(minutes: 15),
          ),
        ),
        const WaitlistEntryItem(
          waitlistId: 'wl-wait',
          doctorId: 'doc-2',
          facilityId: 'fac-1',
          patientId: 'pat-1',
          status: 'Waiting',
          doctorName: 'Dr. Dawit Bekele',
          facilityName: 'Black Lion Hospital',
        ),
      ],
    );

    final bloc = BookingBloc(api: gateway)
      ..add(const BookingLoadMyRequested('token'));

    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider(create: (_) => AppSettingsCubit()),
          BlocProvider.value(value: bloc),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: BookingsScreen(
              onOpenTicket: (_) {},
              onCancelAppointment: (_) {},
              onRefresh: () {},
              onAcceptWaitlistOffer: (entry) => bloc.add(
                BookingWaitlistAcceptRequested(
                  accessToken: 'token',
                  waitlistId: entry.waitlistId,
                ),
              ),
              onDeclineWaitlistOffer: (entry) => bloc.add(
                BookingWaitlistDeclineRequested(
                  accessToken: 'token',
                  waitlistId: entry.waitlistId,
                ),
              ),
              onLeaveWaitlist: (entry) => bloc.add(
                BookingWaitlistLeaveRequested(
                  accessToken: 'token',
                  waitlistId: entry.waitlistId,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Waitlist'), findsOneWidget);
    expect(find.text('Dr. Selam Tadesse'), findsOneWidget);
    expect(find.textContaining('Expires in '), findsOneWidget);
    expect(find.text('Accept'), findsOneWidget);
    expect(find.text('Decline'), findsOneWidget);
    expect(find.text('Dr. Dawit Bekele'), findsOneWidget);
    expect(find.text('Leave waitlist'), findsOneWidget);

    await tester.tap(find.text('Accept'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(gateway.acceptedId, 'wl-offer');

    await tester.tap(find.text('Leave waitlist'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(gateway.leftId, 'wl-wait');

    await bloc.close();
  });
}
