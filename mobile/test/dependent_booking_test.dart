import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mediconnect_mobile/core/l10n/app_strings.dart';
import 'package:mediconnect_mobile/design/theme.dart';
import 'package:mediconnect_mobile/features/booking/domain/booking_models.dart';
import 'package:mediconnect_mobile/features/booking/presentation/booking_bloc.dart';
import 'package:mediconnect_mobile/features/booking/presentation/bookings_screen.dart';
import 'package:mediconnect_mobile/features/booking/presentation/slot_booking_screen.dart';
import 'package:mediconnect_mobile/features/discovery/domain/discovery_models.dart';

import 'waitlist_ui_test.dart' show FakeWaitlistBookingGateway;

void main() {
  testWidgets('SlotBookingScreen allows selecting a dependent for booking', (
    tester,
  ) async {
    String? selectedDependentId;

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
    const dependents = [
      DependentItem(
        dependentId: 'dep-1',
        fullName: 'Hanna Kebede',
        dateOfBirth: '2019-03-10',
        relationship: 'CHILD',
      ),
    ];

    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [BlocProvider(create: (_) => AppSettingsCubit())],
        child: MaterialApp(
          theme: AppTheme.light,
          home: SlotBookingScreen(
            facility: facility,
            doctor: doctor,
            slots: const [
              TimeSlotItem(
                slotId: 'slot-1',
                startTimeEat: '09:00',
                endTimeEat: '09:30',
                status: 'AVAILABLE',
              ),
            ],
            dependents: dependents,
            onDependentChanged: (id) => selectedDependentId = id,
            onConfirmBooking: (_, _) {},
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Booking for'), findsOneWidget);
    expect(find.text('Myself'), findsOneWidget);
    expect(find.text('Hanna Kebede · Child'), findsOneWidget);

    await tester.tap(find.text('Hanna Kebede · Child'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(selectedDependentId, 'dep-1');
  });

  testWidgets('BookingsScreen displays dependent name on appointment card', (
    tester,
  ) async {
    final gateway = FakeWaitlistBookingGateway(
      appointments: const [
        AppointmentItem(
          appointmentId: 'appt-1',
          referenceCode: 'MC-DEP1',
          doctorId: 'doc-1',
          facilityId: 'fac-1',
          appointmentDate: '2026-12-20',
          startTime: '09:00',
          endTime: '09:30',
          status: 'Confirmed',
          doctorName: 'Dr. Selam Tadesse',
          facilityName: 'Black Lion Hospital',
          dependentId: 'dep-1',
          dependentName: 'Hanna Kebede',
          dependentRelationship: 'CHILD',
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
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('For: Hanna Kebede (CHILD)'), findsOneWidget);
  });
}
