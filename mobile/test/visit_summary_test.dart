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
    'BookingsScreen displays consultation summary and follow-up on Completed card',
    (tester) async {
      final gateway = FakeWaitlistBookingGateway(
        appointments: const [
          AppointmentItem(
            appointmentId: 'appt-1',
            referenceCode: 'MC-SUM1',
            doctorId: 'doc-1',
            facilityId: 'fac-1',
            appointmentDate: '2026-12-10',
            startTime: '10:00',
            endTime: '10:30',
            status: 'Completed',
            doctorName: 'Dr. Selam Tadesse',
            facilityName: 'Black Lion Hospital',
            consultationSummary: 'Blood pressure stable. Continue medication.',
            followUpRecommendation: '2_WEEKS',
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
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('Visit summary'), findsOneWidget);
      expect(
        find.text('Blood pressure stable. Continue medication.'),
        findsOneWidget,
      );
      expect(find.text('Follow-up in 2 weeks'), findsOneWidget);
    },
  );
}
