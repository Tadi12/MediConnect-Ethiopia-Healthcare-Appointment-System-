import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mediconnect_mobile/core/l10n/app_strings.dart';
import 'package:mediconnect_mobile/design/theme.dart';
import 'package:mediconnect_mobile/features/booking/data/booking_api_client.dart';
import 'package:mediconnect_mobile/features/booking/domain/booking_models.dart';
import 'package:mediconnect_mobile/features/schedules/data/doctor_management_api_client.dart';
import 'package:mediconnect_mobile/features/schedules/presentation/doctor_dashboard_screen.dart';

class _FakeDoctorApi extends DoctorManagementApiClient {
  _FakeDoctorApi({this.failProfile = false})
    : super(client: MockClient((_) async => http.Response('{}', 200)));

  final bool failProfile;

  @override
  Future<DoctorProfileDetail> getMyProfile({
    required String accessToken,
  }) async {
    if (failProfile) throw Exception('offline');
    return const DoctorProfileDetail(
      doctorId: 'd1',
      facilityId: 'f1',
      fullName: 'Dr. Selam Bekele',
      licenseNumber: 'LIC-1',
      consultationFeeEtb: 500,
      spokenLanguages: 'English, Amharic',
      isActive: true,
      qualification: 'MD, Internal Medicine',
      schedules: [],
    );
  }
}

class _FakeBookingApi extends BookingApiClient {
  _FakeBookingApi(this.today, {this.failReschedule = false})
    : super(client: MockClient((_) async => http.Response('{}', 200)));

  final String today;
  final bool failReschedule;

  AppointmentItem _item({
    required String id,
    required String status,
    required String date,
    required String start,
  }) {
    return AppointmentItem(
      appointmentId: id,
      referenceCode: 'MC-$id',
      doctorId: 'd1',
      facilityId: 'f1',
      appointmentDate: date,
      startTime: start,
      endTime: '10:00',
      status: status,
      visitType: 'INITIAL',
      patientName: 'Abebe Kebede',
      reasonForVisit: 'Persistent cough',
    );
  }

  @override
  Future<List<AppointmentItem>> getDoctorQueue({
    required String accessToken,
  }) async {
    return [_item(id: 'a1', status: 'Pending', date: today, start: '09:00')];
  }

  @override
  Future<List<AppointmentItem>> getMyAppointments({
    required String accessToken,
  }) async {
    return [
      _item(id: 'a2', status: 'Confirmed', date: today, start: '08:30'),
      _item(id: 'a3', status: 'Checked-In', date: today, start: '09:30'),
    ];
  }

  @override
  Future<List<RescheduleRequestItem>> listPendingRescheduleRequestsForDoctor({
    required String accessToken,
  }) async {
    if (failReschedule) throw Exception('reschedule endpoint unavailable');
    final start = DateTime.utc(2026, 12, 20, 6, 30);
    return [
      RescheduleRequestItem(
        requestId: 'r1',
        appointmentId: 'a1',
        referenceCode: 'MC-A1',
        patientId: 'p1',
        patientName: 'Abebe Kebede',
        patientPhone: '+251900000000',
        status: 'Pending',
        requestedAt: DateTime.utc(2026, 12, 15, 5),
        newSlotStartUtc: start,
        newSlotEndUtc: start.add(const Duration(minutes: 30)),
        oldSlotStartUtc: start.subtract(const Duration(days: 1)),
        oldSlotEndUtc: start
            .subtract(const Duration(days: 1))
            .add(const Duration(minutes: 30)),
      ),
    ];
  }
}

String _todayEat() {
  final nowEat = DateTime.now().toUtc().add(const Duration(hours: 3));
  return '${nowEat.year}-${nowEat.month.toString().padLeft(2, '0')}-${nowEat.day.toString().padLeft(2, '0')}';
}

Future<void> _pumpDashboard(
  WidgetTester tester, {
  bool failProfile = false,
  bool failReschedule = false,
}) async {
  tester.view.physicalSize = const Size(1280, 900);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    BlocProvider(
      create: (_) => AppSettingsCubit(),
      child: MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: DoctorDashboardScreen(
            accessToken: 'token',
            bookingApi: _FakeBookingApi(
              _todayEat(),
              failReschedule: failReschedule,
            ),
            doctorApi: _FakeDoctorApi(failProfile: failProfile),
            onOpenRequests: () {},
            onOpenSchedule: () {},
            onOpenRescheduleRequests: () {},
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('doctor dashboard renders populated state', (tester) async {
    await _pumpDashboard(tester);

    expect(find.text('Dr. Selam Bekele'), findsWidgets);
    expect(find.text('Pending Requests'), findsWidgets);
    expect(find.text('Abebe Kebede'), findsWidgets);
    expect(tester.takeException(), isNull);

    await tester.drag(find.byType(ListView), const Offset(0, -600));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('one failed dashboard endpoint does not blank the screen', (
    tester,
  ) async {
    await _pumpDashboard(tester, failReschedule: true);

    expect(find.text('Could not load your dashboard'), findsNothing);
    expect(find.text('Dr. Selam Bekele'), findsWidgets);
    expect(find.text('Abebe Kebede'), findsWidgets);
    expect(
      find.text('Some dashboard sections could not be refreshed.'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('profile failure still shows the dashboard error state', (
    tester,
  ) async {
    await _pumpDashboard(tester, failProfile: true);

    expect(find.text('Could not load your dashboard'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
