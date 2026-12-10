import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/utils/ethiopian_calendar.dart';
import '../../../design/tokens.dart';
import '../../booking/data/booking_api_client.dart';
import '../../booking/domain/booking_models.dart';
import '../../booking/presentation/booking_bloc.dart';
import '../../booking/presentation/bookings_screen.dart';
import '../../booking/presentation/qr_ticket_screen.dart';
import '../../booking/presentation/slot_booking_screen.dart';
import '../../booking/presentation/staff_approvals_screen.dart';
import '../../discovery/data/discovery_api_client.dart';
import '../../discovery/domain/discovery_models.dart';
import '../../discovery/presentation/discovery_bloc.dart';
import '../../discovery/presentation/discovery_screen.dart';
import '../../notifications/data/notification_api_client.dart';
import '../../notifications/presentation/notifications_screen.dart';
import '../../qr/data/checkin_api_client.dart';
import '../../qr/presentation/staff_checkin_screen.dart';
import '../../reports/data/report_api_client.dart';
import '../../reports/presentation/facility_reports_screen.dart';
import '../../schedules/data/schedule_api_client.dart';
import '../../schedules/presentation/doctor_schedule_screen.dart';
import '../../sync/data/local_cache_store.dart';
import '../../sync/data/sync_api_client.dart';
import '../../sync/presentation/sync_cubit.dart';
import '../../sync/presentation/sync_status_banner.dart';
import '../domain/auth_models.dart';
import 'auth_bloc.dart';

class HomeShellScreen extends StatefulWidget {
  const HomeShellScreen({
    super.key,
    required this.session,
    this.discoveryGateway,
    this.bookingGateway,
    this.checkInGateway,
    this.syncGateway,
    this.reportGateway,
    this.scheduleGateway,
    this.notificationGateway,
    this.cacheStore,
    this.initialSyncState,
  });

  final AuthSession session;
  final DiscoveryGateway? discoveryGateway;
  final BookingGateway? bookingGateway;
  final CheckInGateway? checkInGateway;
  final SyncGateway? syncGateway;
  final ReportGateway? reportGateway;
  final ScheduleGateway? scheduleGateway;
  final NotificationGateway? notificationGateway;
  final LocalCacheStore? cacheStore;
  final SyncState? initialSyncState;

  @override
  State<HomeShellScreen> createState() => _HomeShellScreenState();
}

class _HomeShellScreenState extends State<HomeShellScreen> {
  int _selectedIndex = 0;
  late final DiscoveryBloc _discoveryBloc;
  late final BookingBloc _bookingBloc;
  late final BookingGateway _bookingApi;
  late final CheckInGateway _checkInApi;
  late final ReportGateway _reportApi;
  late final ScheduleGateway _scheduleApi;
  late final NotificationGateway _notificationApi;
  late final SyncCubit _syncCubit;
  bool _hasUnreadNotifications = false;

  @override
  void initState() {
    super.initState();
    _discoveryBloc = DiscoveryBloc(
      api: widget.discoveryGateway ?? DiscoveryApiClient(),
    )..add(const DiscoveryLoadRequested());
    _bookingApi = widget.bookingGateway ?? BookingApiClient();
    _bookingBloc = BookingBloc(api: _bookingApi)
      ..add(BookingLoadMyRequested(widget.session.accessToken));
    _checkInApi = widget.checkInGateway ?? CheckInApiClient();
    _reportApi = widget.reportGateway ?? ReportApiClient();
    _scheduleApi = widget.scheduleGateway ?? ScheduleApiClient();
    _notificationApi = widget.notificationGateway ?? NotificationApiClient();
    final defaultStore = (kIsWeb || defaultTargetPlatform == TargetPlatform.windows)
        ? InMemoryLocalCacheStore()
        : SqliteLocalCacheStore();
    _syncCubit = SyncCubit(
      store: widget.cacheStore ?? defaultStore,
      api: widget.syncGateway ?? SyncApiClient(),
      initialState: widget.initialSyncState,
    );
    _refreshUnreadNotifications();
  }

  Future<void> _refreshUnreadNotifications() async {
    try {
      final items = await _notificationApi.listNotifications(
        accessToken: widget.session.accessToken,
      );
      if (!mounted) return;
      setState(() {
        _hasUnreadNotifications = items.any((n) => !n.isRead);
      });
    } catch (_) {}
  }

  @override
  void dispose() {
    _discoveryBloc.close();
    _bookingBloc.close();
    _syncCubit.close();
    super.dispose();
  }

  bool get _isStaffRole =>
      widget.session.user.role == UserRole.checkInStaff ||
      widget.session.user.role == UserRole.doctor ||
      widget.session.user.role == UserRole.facilityAdmin;

  bool get _isApproverRole =>
      widget.session.user.role == UserRole.doctor ||
      widget.session.user.role == UserRole.facilityAdmin;

  bool get _isAdminRole =>
      widget.session.user.role == UserRole.facilityAdmin ||
      widget.session.user.role == UserRole.systemAdmin;

  Future<void> _openReschedule(AppointmentItem appt) async {
    final tomorrow =
        toEatTime(DateTime.now().toUtc()).add(const Duration(days: 1));
    final dateYmd =
        '${tomorrow.year}-${tomorrow.month.toString().padLeft(2, '0')}-${tomorrow.day.toString().padLeft(2, '0')}';

    List<TimeSlotItem> slots = const [];
    try {
      slots = await _bookingApi.getDoctorSlots(
        accessToken: widget.session.accessToken,
        doctorId: appt.doctorId,
        dateYmd: dateYmd,
      );
    } catch (_) {}

    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SlotBookingScreen(
          facility: FacilitySummary(
            facilityId: appt.facilityId,
            name: 'Reschedule appointment',
            facilityType: '',
            city: '',
            address: appt.referenceCode,
            approvalPolicy: 'AUTO_CONFIRM',
            averageRating: 0,
          ),
          doctor: DoctorSummary(
            doctorId: appt.doctorId,
            facilityId: appt.facilityId,
            fullName: 'Select new time slot',
            consultationFeeEtb: 0,
            spokenLanguages: '',
          ),
          slots: slots,
          onConfirmBooking: (slot, _) async {
            await _bookingApi.rescheduleAppointment(
              accessToken: widget.session.accessToken,
              appointmentId: appt.appointmentId,
              newSlotId: slot.slotId,
            );
            if (!mounted) return;
            _bookingBloc.add(BookingLoadMyRequested(widget.session.accessToken));
            Navigator.of(context).pop();
          },
        ),
      ),
    );
  }

  Future<void> _openSlotBooking(
    FacilitySummary facility,
    DoctorSummary doctor,
  ) async {
    final tomorrow =
        toEatTime(DateTime.now().toUtc()).add(const Duration(days: 1));
    final dateYmd =
        '${tomorrow.year}-${tomorrow.month.toString().padLeft(2, '0')}-${tomorrow.day.toString().padLeft(2, '0')}';

    List<TimeSlotItem> slots = const [];
    try {
      slots = await _bookingApi.getDoctorSlots(
        accessToken: widget.session.accessToken,
        doctorId: doctor.doctorId,
        dateYmd: dateYmd,
      );
    } catch (_) {}

    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SlotBookingScreen(
          facility: facility,
          doctor: doctor,
          slots: slots,
          onConfirmBooking: (slot, reason) async {
            await _bookingApi.createAppointment(
              accessToken: widget.session.accessToken,
              doctorId: doctor.doctorId,
              facilityId: facility.facilityId,
              slotId: slot.slotId,
              idempotencyKey:
                  '${DateTime.now().microsecondsSinceEpoch}-${slot.slotId}',
              reasonForVisit: reason,
            );
            if (!mounted) return;
            _bookingBloc.add(BookingLoadMyRequested(widget.session.accessToken));
            Navigator.of(context).pop();
            setState(() => _selectedIndex = 1);
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<AppSettingsCubit>().state;
    final s = AppStrings(settings.language);
    final t = Theme.of(context).textTheme;
    final c = context.colors;

    final destinations = <NavigationDestination>[
      NavigationDestination(
        icon: Icon(
          _isApproverRole
              ? Icons.fact_check_outlined
              : Icons.local_hospital_outlined,
        ),
        label: _isApproverRole ? 'Approvals' : s.homeTab,
      ),
      NavigationDestination(
        icon: Icon(
          _isStaffRole ? Icons.qr_code_scanner_outlined : Icons.calendar_today_outlined,
        ),
        label: _isStaffRole ? 'Check-In' : s.bookingsTab,
      ),
      if (_isAdminRole || _isApproverRole)
        NavigationDestination(
          icon: Icon(
            _isAdminRole ? Icons.analytics_outlined : Icons.schedule_outlined,
          ),
          label: _isAdminRole ? 'Reports' : 'Schedule',
        ),
      NavigationDestination(
        icon: const Icon(Icons.person_outline),
        label: s.profileTab,
      ),
    ];

    final profileTabIndex = (_isAdminRole || _isApproverRole) ? 3 : 2;

    Widget bodyContent() {
      if (_selectedIndex == 0) {
        if (_isApproverRole) {
          return StaffApprovalsScreen(
            accessToken: widget.session.accessToken,
            api: _bookingApi,
          );
        }
        return DiscoveryScreen(onSelectDoctor: _openSlotBooking);
      }
      if (_selectedIndex == 1) {
        if (_isStaffRole) {
          return StaffCheckInScreen(
            accessToken: widget.session.accessToken,
            api: _checkInApi,
          );
        }
        return BookingsScreen(
          onRefresh: () => _bookingBloc
              .add(BookingLoadMyRequested(widget.session.accessToken)),
          onCancelAppointment: (appt) => _bookingBloc.add(BookingCancelRequested(
            accessToken: widget.session.accessToken,
            appointmentId: appt.appointmentId,
          )),
          onRescheduleAppointment: _openReschedule,
          onSubmitReview: (appt, rating, comment) =>
              _bookingBloc.add(BookingReviewRequested(
            accessToken: widget.session.accessToken,
            appointmentId: appt.appointmentId,
            rating: rating,
            comment: comment,
          )),
          onOpenTicket: (appt) => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => QrTicketScreen(appointment: appt),
            ),
          ),
        );
      }
      if (_selectedIndex == 2 && (_isAdminRole || _isApproverRole)) {
        final discState = _discoveryBloc.state;
        final firstFacilityId =
            (discState is DiscoveryLoaded && discState.facilities.isNotEmpty)
                ? discState.facilities.first.facilityId
                : '00000000-0000-0000-0000-000000000000';
        if (_isAdminRole) {
          return FacilityReportsScreen(
            accessToken: widget.session.accessToken,
            facilityId: firstFacilityId,
            api: _reportApi,
          );
        }
        return DoctorScheduleScreen(
          accessToken: widget.session.accessToken,
          doctorId: widget.session.user.userId,
          api: _scheduleApi,
        );
      }
      if (_selectedIndex != profileTabIndex) {
        return const SizedBox.shrink();
      }

      return ListView(
        padding: const EdgeInsets.all(Space.s16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(Space.s16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(widget.session.user.email, style: t.titleMedium),
                  const SizedBox(height: Space.s4),
                  Text(
                    '${widget.session.user.phoneE164} · ${widget.session.user.role.displayName}',
                    style: t.bodyMedium?.copyWith(color: c.text2),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: Space.s16),
          ListTile(
            leading: const Icon(Icons.translate_outlined),
            title: Text(s.languageLabel),
            trailing: Text(
              settings.language == AppLanguage.en ? 'English' : 'አማርኛ',
              style: t.bodyMedium?.copyWith(color: c.text2),
            ),
            onTap: () => context.read<AppSettingsCubit>().toggleLanguage(),
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.event_outlined),
            title: Text(s.calendarLabel),
            trailing: Text(
              settings.calendar == CalendarPreference.gc ? 'Gregorian' : "Ge'ez",
              style: t.bodyMedium?.copyWith(color: c.text2),
            ),
            onTap: () => context.read<AppSettingsCubit>().toggleCalendar(),
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.brightness_6_outlined),
            title: Text(s.themeLabel),
            trailing: Text(
              settings.themeMode == ThemeMode.dark ? 'Dark' : 'Light',
              style: t.bodyMedium?.copyWith(color: c.text2),
            ),
            onTap: () => context.read<AppSettingsCubit>().toggleThemeMode(),
          ),
          const SizedBox(height: Space.s24),
          OutlinedButton.icon(
            onPressed: () =>
                context.read<AuthBloc>().add(const AuthLogoutRequested()),
            icon: const Icon(Icons.logout_outlined),
            label: Text(s.signOut),
          ),
        ],
      );
    }

    return MultiBlocProvider(
      providers: [
        BlocProvider.value(value: _discoveryBloc),
        BlocProvider.value(value: _bookingBloc),
        BlocProvider.value(value: _syncCubit),
      ],
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isExpanded = constraints.maxWidth >= 840;
          final mainPane = Column(
            children: [
              Flexible(
                fit: FlexFit.loose,
                child: SingleChildScrollView(
                  child: SyncStatusBanner(
                    onSyncNow: () =>
                        _syncCubit.syncNow(widget.session.accessToken),
                  ),
                ),
              ),
              Expanded(
                child: AnimatedSwitcher(
                  duration: AppMotion.fast,
                  switchInCurve: AppMotion.ease,
                  switchOutCurve: AppMotion.ease,
                  child: KeyedSubtree(
                    key: ValueKey(_selectedIndex),
                    child: bodyContent(),
                  ),
                ),
              ),
            ],
          );
          return Scaffold(
            appBar: AppBar(
              title: Text(s.appTitle),
              actions: [
                Semantics(
                  label: _hasUnreadNotifications
                      ? 'Notifications, unread'
                      : 'Notifications',
                  button: true,
                  child: IconButton(
                    tooltip: 'Notifications',
                    onPressed: () async {
                      await Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => NotificationsScreen(
                            accessToken: widget.session.accessToken,
                            api: _notificationApi,
                          ),
                        ),
                      );
                      _refreshUnreadNotifications();
                    },
                    icon: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        const Icon(Icons.notifications_outlined),
                        if (_hasUnreadNotifications)
                          Positioned(
                            right: 0,
                            top: 0,
                            child: Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: c.brand,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            body: SafeArea(
              child: isExpanded
                  ? Row(
                      children: [
                        NavigationRail(
                          selectedIndex: _selectedIndex,
                          onDestinationSelected: (i) =>
                              setState(() => _selectedIndex = i),
                          labelType: NavigationRailLabelType.all,
                          destinations: destinations
                              .map((d) => NavigationRailDestination(
                                    icon: d.icon,
                                    label: Text(d.label),
                                  ))
                              .toList(),
                        ),
                        const VerticalDivider(width: 1),
                        Expanded(child: mainPane),
                      ],
                    )
                  : mainPane,
            ),
            bottomNavigationBar: isExpanded
                ? null
                : SafeArea(
                    top: false,
                    child: NavigationBar(
                      selectedIndex: _selectedIndex,
                      onDestinationSelected: (i) =>
                          setState(() => _selectedIndex = i),
                      destinations: destinations,
                    ),
                  ),
          );
        },
      ),
    );
  }
}
