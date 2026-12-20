import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mediconnect_mobile/core/l10n/app_strings.dart';
import 'package:mediconnect_mobile/design/theme.dart';
import 'package:mediconnect_mobile/features/booking/domain/booking_models.dart';
import 'package:mediconnect_mobile/features/booking/presentation/booking_bloc.dart';
import 'package:mediconnect_mobile/features/booking/presentation/bookings_screen.dart';

import 'waitlist_ui_test.dart' show FakeWaitlistBookingGateway;

void main() {
  testWidgets(
    'BookingsScreen displays live queue position and wait time on Checked-In card',
    (tester) async {
      final gateway = FakeWaitlistBookingGateway(
        appointments: const [
          AppointmentItem(
            appointmentId: 'appt-q1',
            referenceCode: 'MC-Q1',
            doctorId: 'doc-1',
            facilityId: 'fac-1',
            appointmentDate: '2026-12-17',
            startTime: '09:00',
            endTime: '09:20',
            status: 'Checked-In',
            doctorName: 'Dr. Selam Tadesse',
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
                onLoadQueueStatus: (_) async => const QueueStatusItem(
                  appointmentId: 'appt-q1',
                  status: 'Checked-In',
                  queuePosition: 2,
                  checkedInAhead: 1,
                  avgConsultationMinutes: 20,
                  estimatedWaitMinutes: 20,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('Queue #2'), findsOneWidget);
      expect(find.text('1 ahead · ~20 min wait'), findsOneWidget);
    },
  );
}
