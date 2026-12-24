import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mediconnect_mobile/core/l10n/app_strings.dart';
import 'package:mediconnect_mobile/core/utils/ethiopian_calendar.dart';
import 'package:mediconnect_mobile/design/theme.dart';
import 'package:mediconnect_mobile/features/auth/data/user_profile_api_client.dart';
import 'package:mediconnect_mobile/features/auth/domain/auth_models.dart';
import 'package:mediconnect_mobile/features/auth/domain/user_profile.dart';
import 'package:mediconnect_mobile/features/auth/presentation/home_shell_screen.dart';
import 'package:mediconnect_mobile/features/booking/domain/booking_models.dart';
import 'package:mediconnect_mobile/features/booking/presentation/booking_bloc.dart';
import 'package:mediconnect_mobile/features/booking/presentation/bookings_screen.dart';
import 'package:mediconnect_mobile/features/booking/presentation/slot_booking_screen.dart';
import 'package:mediconnect_mobile/features/discovery/data/discovery_api_client.dart';
import 'package:mediconnect_mobile/features/discovery/domain/discovery_models.dart';
import 'package:mediconnect_mobile/features/notifications/data/notification_api_client.dart';
import 'package:mediconnect_mobile/features/sync/data/local_cache_store.dart';
import 'package:mediconnect_mobile/features/sync/data/sync_api_client.dart';

import 'waitlist_ui_test.dart' show FakeWaitlistBookingGateway;

const _facility = FacilitySummary(
  facilityId: 'f1',
  name: 'Black Lion Hospital',
  facilityType: 'REFERRAL_HOSPITAL',
  city: 'Addis Ababa',
  address: 'Churchill Ave',
  approvalPolicy: 'MANUAL',
  averageRating: 4.5,
);

const _doctor = DoctorSummary(
  doctorId: 'd1',
  facilityId: 'f1',
  fullName: 'Dr. Selam Tadesse',
  spokenLanguages: 'Amharic, English',
  consultationFeeEtb: 500,
);

AppointmentItem _appt({
  required String id,
  required String ref,
  required String status,
  required String date,
  required String doctorName,
  String visitType = 'INITIAL',
  String? dependentId,
}) {
  return AppointmentItem(
    appointmentId: id,
    referenceCode: ref,
    doctorId: 'd1',
    facilityId: 'f1',
    appointmentDate: date,
    startTime: '09:00',
    endTime: '09:30',
    status: status,
    doctorName: doctorName,
    facilityName: 'Black Lion Hospital',
    visitType: visitType,
    dependentId: dependentId,
  );
}

class _FakeDiscoveryGateway implements DiscoveryGateway {
  @override
  Future<List<FacilitySummary>> listFacilities({String? query}) async => const [
    _facility,
  ];

  @override
  Future<List<DoctorSummary>> listDoctors({
    String? facilityId,
    String? query,
  }) async => const [_doctor];
}

class _FakeNotificationGateway implements NotificationGateway {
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

class _FakeUserProfileGateway implements UserProfileGateway {
  @override
  Future<UserProfile> getMyProfile({required String accessToken}) async =>
      const UserProfile(
        userId: '1',
        role: UserRole.patient,
        phoneE164: '+251911223344',
        email: 'user@example.et',
        preferredLang: 'en',
        calendarPref: 'GC',
        fullName: 'Abebe Kebede',
      );

  @override
  Future<UserProfile> updateMyProfile({
    required String accessToken,
    required Map<String, Object?> patch,
  }) async => throw UnimplementedError();

  @override
  Future<UserProfile> uploadMyAvatar({
    required String accessToken,
    required String mimeType,
    required List<int> bytes,
  }) async => throw UnimplementedError();
}

class _FakeSyncGateway implements SyncGateway {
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

class _RebookBookingGateway extends FakeWaitlistBookingGateway {
  _RebookBookingGateway({
    required super.appointments,
    required this.dependents,
    required this.slotsByDate,
    this.firstSlotsCompleter,
  });

  final List<DependentItem> dependents;
  final Map<String, List<TimeSlotItem>> slotsByDate;
  final Completer<List<TimeSlotItem>>? firstSlotsCompleter;
  final List<String> requestedDates = [];

  @override
  Future<List<DependentItem>> getMyDependents({
    required String accessToken,
  }) async => dependents;

  @override
  Future<List<TimeSlotItem>> getDoctorSlots({
    required String accessToken,
    required String doctorId,
    required String dateYmd,
  }) async {
    requestedDates.add(dateYmd);
    if (firstSlotsCompleter != null && requestedDates.length == 1) {
      return firstSlotsCompleter!.future;
    }
    return slotsByDate[dateYmd] ?? const [];
  }
}

void _setSurface(WidgetTester tester, {Size size = const Size(800, 2400)}) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

Future<AppSettingsCubit> _pumpShell(
  WidgetTester tester, {
  required _RebookBookingGateway bookingGateway,
}) async {
  _setSurface(tester, size: const Size(800, 2000));
  final cubit = AppSettingsCubit();
  addTearDown(cubit.close);
  await tester.pumpWidget(
    MultiBlocProvider(
      providers: [BlocProvider<AppSettingsCubit>.value(value: cubit)],
      child: MaterialApp(
        theme: AppTheme.light,
        home: HomeShellScreen(
          session: const AuthSession(
            accessToken: 'token',
            refreshToken: 'refresh',
            user: AuthUser(
              userId: '1',
              phoneE164: '+251911223344',
              email: 'user@example.et',
              role: UserRole.patient,
            ),
          ),
          initialIndex: 2,
          discoveryGateway: _FakeDiscoveryGateway(),
          bookingGateway: bookingGateway,
          syncGateway: _FakeSyncGateway(),
          notificationGateway: _FakeNotificationGateway(),
          userProfileGateway: _FakeUserProfileGateway(),
          cacheStore: InMemoryLocalCacheStore(),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
  await tester.pump(const Duration(milliseconds: 100));
  return cubit;
}

String _ymd(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

void main() {
  group('History tab', () {
    testWidgets(
      'shows only finished appointments, newest first, with Rebook action',
      (tester) async {
        _setSurface(tester);
        final gateway = FakeWaitlistBookingGateway(
          appointments: [
            _appt(
              id: 'appt-active',
              ref: 'MC-ACTIVE',
              status: 'Confirmed',
              date: '2026-12-25',
              doctorName: 'Dr. Alex Active',
            ),
            _appt(
              id: 'appt-completed',
              ref: 'MC-COMP',
              status: 'Completed',
              date: '2026-12-20',
              doctorName: 'Dr. Selam Tadesse',
            ),
            _appt(
              id: 'appt-cancelled',
              ref: 'MC-CANC',
              status: 'Cancelled',
              date: '2026-12-18',
              doctorName: 'Dr. Dawit Bekele',
            ),
            _appt(
              id: 'appt-rejected',
              ref: 'MC-REJ',
              status: 'Rejected',
              date: '2026-12-17',
              doctorName: 'Dr. Hana Tesfaye',
            ),
            _appt(
              id: 'appt-expired',
              ref: 'MC-EXP',
              status: 'Expired',
              date: '2026-12-16',
              doctorName: 'Dr. Lidiya Alemu',
            ),
            _appt(
              id: 'appt-missed',
              ref: 'MC-MISS',
              status: 'Missed',
              date: '2026-12-15',
              doctorName: 'Dr. Yonas Girma',
            ),
          ],
        );

        final bloc = BookingBloc(api: gateway)
          ..add(const BookingLoadMyRequested('token'));
        addTearDown(bloc.close);
        AppointmentItem? rebooked;
        var bookedFromEmpty = false;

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
                  historyOnly: true,
                  onRebook: (appt) => rebooked = appt,
                  onBookAppointment: () => bookedFromEmpty = true,
                  onOpenTicket: (_) {},
                  onCancelAppointment: (_) {},
                  onRefresh: () {},
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        await tester.pump(const Duration(milliseconds: 100));

        expect(find.text('Appointment History'), findsOneWidget);
        expect(
          find.text('Finished, cancelled and missed visits'),
          findsOneWidget,
        );
        expect(find.text('Dr. Alex Active'), findsNothing);
        expect(find.text('Dr. Selam Tadesse'), findsOneWidget);
        expect(find.text('Dr. Dawit Bekele'), findsOneWidget);
        expect(find.text('Dr. Hana Tesfaye'), findsOneWidget);
        expect(find.text('Dr. Lidiya Alemu'), findsOneWidget);
        expect(find.text('Dr. Yonas Girma'), findsOneWidget);
        expect(find.text('Rebook'), findsNWidgets(5));
        expect(bookedFromEmpty, isFalse);

        // Newest finished appointment is shown first.
        final expectedRefs = [
          'MC-COMP',
          'MC-CANC',
          'MC-REJ',
          'MC-EXP',
          'MC-MISS',
        ];
        var lastY = double.negativeInfinity;
        for (final ref in expectedRefs) {
          final y = tester.getTopLeft(find.text(ref)).dy;
          expect(y, greaterThan(lastY));
          lastY = y;
        }

        // History filter chips narrow the list.
        await tester.tap(find.widgetWithText(ChoiceChip, 'Cancelled'));
        await tester.pumpAndSettle();
        expect(find.text('Dr. Dawit Bekele'), findsOneWidget);
        expect(find.text('Dr. Selam Tadesse'), findsNothing);

        await tester.tap(find.widgetWithText(ChoiceChip, 'All (5)'));
        await tester.pumpAndSettle();

        final rebookButton = find.widgetWithText(FilledButton, 'Rebook').first;
        await tester.ensureVisible(rebookButton);
        await tester.pump(const Duration(milliseconds: 100));
        await tester.tap(rebookButton);
        await tester.pump();
        expect(rebooked?.appointmentId, 'appt-completed');
      },
    );

    testWidgets('shows the history empty state when nothing is finished', (
      tester,
    ) async {
      _setSurface(tester);
      final gateway = FakeWaitlistBookingGateway(
        appointments: [
          _appt(
            id: 'appt-active',
            ref: 'MC-ACTIVE',
            status: 'Confirmed',
            date: '2026-12-25',
            doctorName: 'Dr. Alex Active',
          ),
        ],
      );
      final bloc = BookingBloc(api: gateway)
        ..add(const BookingLoadMyRequested('token'));
      addTearDown(bloc.close);
      var booked = false;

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
                historyOnly: true,
                onRebook: (_) {},
                onBookAppointment: () => booked = true,
                onOpenTicket: (_) {},
                onCancelAppointment: (_) {},
                onRefresh: () {},
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('No appointment history yet'), findsOneWidget);
      expect(find.text('Dr. Alex Active'), findsNothing);
      await tester.tap(find.text('Book Appointment'));
      await tester.pump();
      expect(booked, isTrue);
    });
  });

  group('Rebook flow', () {
    final completedAppt = _appt(
      id: 'appt-completed',
      ref: 'MC-OLD',
      status: 'Completed',
      date: '2026-12-20',
      doctorName: 'Dr. Selam Tadesse',
      visitType: 'FOLLOW_UP',
      dependentId: 'dep-1',
    );
    const dependents = [
      DependentItem(
        dependentId: 'dep-1',
        fullName: 'Hanna Kebede',
        dateOfBirth: '2019-03-10',
        relationship: 'CHILD',
      ),
    ];

    testWidgets('shows a loading state while it searches for a free slot', (
      tester,
    ) async {
      final completer = Completer<List<TimeSlotItem>>();
      final gateway = _RebookBookingGateway(
        appointments: [completedAppt],
        dependents: dependents,
        slotsByDate: const {},
        firstSlotsCompleter: completer,
      );
      await _pumpShell(tester, bookingGateway: gateway);
      await tester.pumpAndSettle();

      final rebook = find.text('Rebook');
      await tester.ensureVisible(rebook);
      await tester.pumpAndSettle();
      await tester.tap(rebook);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('Finding a free slot...'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.byType(SlotBookingScreen), findsNothing);

      completer.complete(const [
        TimeSlotItem(
          slotId: 'slot-match',
          startTimeEat: '09:00',
          endTimeEat: '09:30',
          status: 'AVAILABLE',
        ),
      ]);
      await tester.pumpAndSettle();

      expect(find.text('Finding a free slot...'), findsNothing);
      expect(find.byType(SlotBookingScreen), findsOneWidget);
      expect(find.text('Booking summary'), findsOneWidget);
      expect(
        find.text('Hanna Kebede (Child) · Follow-up · 500 ETB'),
        findsOneWidget,
      );
      expect(gateway.requestedDates, hasLength(1));
    });

    testWidgets('selects the same time on the next date when free', (
      tester,
    ) async {
      final tomorrow = toEatTime(
        DateTime.now().toUtc(),
      ).add(const Duration(days: 1));
      final firstDay = DateTime(tomorrow.year, tomorrow.month, tomorrow.day);
      final secondDay = firstDay.add(const Duration(days: 1));
      final firstYmd = _ymd(firstDay);
      final secondYmd = _ymd(secondDay);

      final gateway = _RebookBookingGateway(
        appointments: [completedAppt],
        dependents: dependents,
        slotsByDate: {
          firstYmd: const [
            TimeSlotItem(
              slotId: 'slot-other',
              startTimeEat: '10:00',
              endTimeEat: '10:30',
              status: 'AVAILABLE',
            ),
          ],
          secondYmd: const [
            TimeSlotItem(
              slotId: 'slot-day2',
              startTimeEat: '09:00',
              endTimeEat: '09:30',
              status: 'AVAILABLE',
            ),
          ],
        },
      );
      await _pumpShell(tester, bookingGateway: gateway);
      await tester.pumpAndSettle();

      final rebook = find.text('Rebook');
      await tester.ensureVisible(rebook);
      await tester.pumpAndSettle();
      await tester.tap(rebook);
      await tester.pumpAndSettle();

      expect(find.text('Finding a free slot...'), findsNothing);
      expect(gateway.requestedDates, [firstYmd, secondYmd]);
      expect(find.byType(SlotBookingScreen), findsOneWidget);
      expect(find.text('Booking summary'), findsOneWidget);
      expect(find.textContaining(secondYmd), findsOneWidget);
      expect(
        find.text('Hanna Kebede (Child) · Follow-up · 500 ETB'),
        findsOneWidget,
      );
    });
  });
}
