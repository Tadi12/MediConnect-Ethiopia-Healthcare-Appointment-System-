import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mediconnect_mobile/core/l10n/app_strings.dart';
import 'package:mediconnect_mobile/core/utils/ethiopian_calendar.dart';
import 'package:mediconnect_mobile/design/theme.dart';
import 'package:mediconnect_mobile/features/booking/data/booking_api_client.dart';
import 'package:mediconnect_mobile/features/booking/domain/booking_models.dart';
import 'package:mediconnect_mobile/features/booking/presentation/doctor_appointment_queue_screen.dart';

class _FakeGateway implements BookingGateway {
  _FakeGateway(this._items);
  final List<AppointmentItem> _items;

  @override
  Future<List<AppointmentItem>> getDoctorQueue({
    required String accessToken,
  }) async => _items;

  @override
  Future<List<AppointmentItem>> getStaffQueue({
    required String accessToken,
  }) async => _items;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('doctor queue filters, details sheet, and consultation open', (
    tester,
  ) async {
    final now = toEatTime(DateTime.now().toUtc());
    final today =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    AppointmentItem item(String id, String status, String name) =>
        AppointmentItem(
          appointmentId: id,
          referenceCode: 'MC-$id',
          doctorId: 'd1',
          facilityId: 'f1',
          appointmentDate: today,
          startTime: '09:00',
          endTime: '09:30',
          status: status,
          patientName: name,
          facilityName: 'Test Clinic',
          reasonForVisit: 'Headache',
        );
    final gateway = _FakeGateway([
      item('a1', 'Checked-In', 'Abebe Kebede'),
      item('a2', 'Confirmed', 'Sara Alemu'),
      item('a3', 'Completed', 'Mulu Tadesse'),
      item('a4', 'Cancelled', 'Girma Bekele'),
    ]);

    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      BlocProvider(
        create: (_) => AppSettingsCubit(),
        child: MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: DoctorAppointmentQueueScreen(
              accessToken: 'preview',
              api: gateway,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Abebe Kebede'), findsOneWidget);
    // Header shows the formatted date label, not a closure tear-off.
    expect(find.textContaining('Today,'), findsOneWidget);
    expect(find.textContaining('Closure'), findsNothing);

    // Start Consultation opens the completion screen; popping back with
    // false leaves the queue untouched.
    await tester.tap(find.text('Start Consultation'));
    await tester.pumpAndSettle();
    final nav = tester.state<NavigatorState>(find.byType(Navigator).first);
    nav.pop(false);
    await tester.pumpAndSettle();
    expect(find.text('Abebe Kebede'), findsOneWidget);

    // Confirmed filter -> Open Details sheet -> Close details.
    // Chip order: Checked-In, In Consultation, Confirmed, Completed, Cancelled.
    await tester.ensureVisible(find.byType(ChoiceChip).at(2));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(ChoiceChip).at(2));
    await tester.pumpAndSettle();
    expect(find.text('Sara Alemu'), findsOneWidget);
    await tester.tap(find.text('Open Details'));
    await tester.pumpAndSettle();
    expect(find.text('Clinical reason'), findsWidgets);
    await tester.tap(find.text('Close details'));
    await tester.pumpAndSettle();
    expect(find.text('Sara Alemu'), findsOneWidget);

    // Remaining filters show their own appointments.
    await tester.ensureVisible(find.byType(ChoiceChip).at(3));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(ChoiceChip).at(3));
    await tester.pumpAndSettle();
    expect(find.text('Mulu Tadesse'), findsOneWidget);

    await tester.ensureVisible(find.byType(ChoiceChip).at(4));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(ChoiceChip).at(4));
    await tester.pumpAndSettle();
    expect(find.text('Girma Bekele'), findsOneWidget);

    expect(tester.takeException(), isNull);
  });
}
