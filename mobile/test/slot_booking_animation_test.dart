import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mediconnect_mobile/core/l10n/app_strings.dart';
import 'package:mediconnect_mobile/design/theme.dart';
import 'package:mediconnect_mobile/features/booking/domain/booking_models.dart';
import 'package:mediconnect_mobile/features/booking/presentation/slot_booking_screen.dart';
import 'package:mediconnect_mobile/features/discovery/domain/discovery_models.dart';

const _facility = FacilitySummary(
  facilityId: 'f1',
  name: 'Black Lion Specialized Hospital',
  facilityType: 'Public Referral Hospital',
  city: 'Addis Ababa',
  address: 'Churchill Ave',
  approvalPolicy: 'AUTO_CONFIRM',
  averageRating: 4.8,
);

const _doctor = DoctorSummary(
  doctorId: 'd1',
  facilityId: 'f1',
  fullName: 'Dr. Selamawit Tadesse',
  consultationFeeEtb: 500,
  spokenLanguages: 'English, Amharic',
);

const _slots = [
  TimeSlotItem(
    slotId: 's1',
    startTimeEat: '09:00',
    endTimeEat: '09:30',
    status: 'AVAILABLE',
  ),
];

Widget _host({
  required Future<void> Function(TimeSlotItem slot, String reason)
  onConfirmBooking,
}) {
  return BlocProvider(
    create: (_) => AppSettingsCubit(),
    child: MaterialApp(
      theme: AppTheme.light,
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: FilledButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => SlotBookingScreen(
                    facility: _facility,
                    doctor: _doctor,
                    slots: _slots,
                    onConfirmBooking: onConfirmBooking,
                  ),
                ),
              ),
              child: const Text('Open booking'),
            ),
          ),
        ),
      ),
    ),
  );
}

Future<void> _selectSlotAndConfirm(WidgetTester tester) async {
  await tester.tap(find.text('Open booking'));
  await tester.pumpAndSettle();

  final slot = find.text('3:00 - 3:30 Morning');
  await tester.ensureVisible(slot);
  await tester.pumpAndSettle();
  await tester.tap(slot);
  await tester.pumpAndSettle();

  await tester.ensureVisible(find.text('Confirm booking'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Confirm booking'));
}

void main() {
  testWidgets('successful booking shows success state then pops', (
    tester,
  ) async {
    String? confirmedSlotId;
    await tester.pumpWidget(
      _host(
        onConfirmBooking: (slot, _) async {
          confirmedSlotId = slot.slotId;
        },
      ),
    );

    await _selectSlotAndConfirm(tester);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(confirmedSlotId, 's1');
    expect(find.text('Appointment booked'), findsOneWidget);
    expect(
      find.text(
        'Your appointment was booked. Complete the deposit payment in Bookings to confirm it.',
      ),
      findsOneWidget,
    );

    // The success state dismisses itself after a short delay.
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(find.text('Open booking'), findsOneWidget);
    expect(find.text('Appointment booked'), findsNothing);
  });

  testWidgets('failed booking keeps the form and shows the error', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        onConfirmBooking: (slot, _) async {
          throw Exception('Slot just taken');
        },
      ),
    );

    await _selectSlotAndConfirm(tester);
    await tester.pumpAndSettle();

    expect(find.text('Slot just taken'), findsWidgets);
    expect(find.text('Appointment booked'), findsNothing);
    expect(find.text('Confirm booking'), findsOneWidget);
  });
}
