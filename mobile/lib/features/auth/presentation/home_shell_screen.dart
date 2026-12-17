import 'dart:convert';
import 'dart:io' show SocketException;
import 'dart:math';

import 'package:curved_navigation_bar/curved_navigation_bar.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/config/api_config.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/services/network_status_service.dart';
import '../../../core/utils/ethiopian_calendar.dart';
import '../../../design/mediconnect_logo.dart';
import '../../../design/stitch_widgets.dart';
import '../../../design/tokens.dart';
import '../../applier/presentation/applier_shell_screen.dart';
import '../../booking/data/booking_api_client.dart';
import '../../booking/domain/booking_models.dart';
import '../../booking/presentation/booking_bloc.dart';
import '../../booking/presentation/bookings_screen.dart';
import '../../booking/presentation/payment_screen.dart';
import '../../booking/presentation/doctor_appointment_queue_screen.dart';
import '../../booking/presentation/facility_monitor_screen.dart';
import '../../booking/presentation/qr_ticket_screen.dart';
import '../../booking/presentation/slot_booking_screen.dart';
import '../../booking/presentation/staff_approvals_screen.dart';
import '../../discovery/data/discovery_api_client.dart';
import '../../discovery/domain/discovery_models.dart';
import '../../discovery/presentation/discovery_bloc.dart';
import '../../discovery/presentation/discovery_screen.dart';
import '../../discovery/presentation/facility_settings_screen.dart';
import '../../discovery/presentation/department_management_screen.dart';
import '../../discovery/presentation/system_admin_facilities_screen.dart';
import '../../facility_registration/data/facility_application_api_client.dart';
import '../../facility_registration/presentation/admin_facility_applications_screen.dart';
import '../../notifications/data/notification_api_client.dart';
import '../../notifications/presentation/notifications_screen.dart';
import '../../qr/data/checkin_api_client.dart';
import '../../qr/presentation/staff_checkin_screen.dart';
import '../../reports/data/report_api_client.dart';
import '../../reports/presentation/facility_reports_screen.dart';
import '../../schedules/data/doctor_management_api_client.dart';
import '../../schedules/data/schedule_api_client.dart';
import '../../schedules/presentation/doctor_profile_editor_screen.dart';
import '../../schedules/presentation/doctor_dashboard_screen.dart';
import '../../schedules/presentation/doctor_schedule_screen.dart';
import '../../schedules/presentation/facility_doctors_screen.dart';
import '../../sync/data/local_cache_store.dart';
import '../../sync/data/sync_api_client.dart';
import '../../sync/presentation/sync_cubit.dart';
import '../../sync/presentation/sync_status_banner.dart';
import '../data/user_profile_api_client.dart';
import '../domain/auth_models.dart';
import '../domain/user_profile.dart';
import 'auth_bloc.dart';
import 'edit_profile_screen.dart';
import 'settings_screen.dart';
import '../../../core/utils/error_message.dart';

class HomeShellAppBarTitle extends StatelessWidget {
  const HomeShellAppBarTitle({super.key});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final availableWidth = constraints.maxWidth;
        if (!availableWidth.isFinite || availableWidth >= 56) {
          return const Row(
            children: [
              MediConnectLogo(size: 24),
              SizedBox(width: Space.s8),
              Expanded(child: FitText('MediConnect')),
            ],
          );
        }
        if (availableWidth <= 0) return const SizedBox.shrink();
        if (availableWidth < 24) {
          return MediConnectLogo(size: availableWidth.clamp(0, 24).toDouble());
        }
        return const MediConnectLogo(size: 24);
      },
    );
  }
}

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
    this.doctorManagementGateway,
    this.notificationGateway,
    this.userProfileGateway,
    this.facilityApplicationGateway,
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
  final DoctorManagementGateway? doctorManagementGateway;
  final NotificationGateway? notificationGateway;
  final UserProfileGateway? userProfileGateway;
  final FacilityApplicationGateway? facilityApplicationGateway;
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
  late final DoctorManagementGateway _doctorMgmtApi;
  late final NotificationGateway _notificationApi;
  late final UserProfileGateway _userProfileApi;
  late final FacilityApplicationGateway _facilityApplicationApi;
  UserProfile? _editedProfile;
  int _doctorProfileRevision = 0;
  late final SyncCubit _syncCubit;
  bool _hasUnreadNotifications = false;
  String? _myFacilityId;

  @override
  void initState() {
    super.initState();
    final isApplier = widget.session.user.role == UserRole.applier;
    _discoveryBloc = DiscoveryBloc(
      api: widget.discoveryGateway ?? DiscoveryApiClient(),
    );
    if (!isApplier) {
      _discoveryBloc.add(const DiscoveryLoadRequested());
    }
    _bookingApi = widget.bookingGateway ?? BookingApiClient();
    _bookingBloc = BookingBloc(api: _bookingApi);
    if (!isApplier) {
      _bookingBloc.add(BookingLoadMyRequested(widget.session.accessToken));
    }
    _checkInApi = widget.checkInGateway ?? CheckInApiClient();
    _reportApi = widget.reportGateway ?? ReportApiClient();
    _scheduleApi = widget.scheduleGateway ?? ScheduleApiClient();
    _doctorMgmtApi =
        widget.doctorManagementGateway ?? DoctorManagementApiClient();
    _notificationApi = widget.notificationGateway ?? NotificationApiClient();
    _userProfileApi = widget.userProfileGateway ?? UserProfileApiClient();
    _facilityApplicationApi =
        widget.facilityApplicationGateway ?? FacilityApplicationApiClient();
    final defaultStore =
        (kIsWeb || defaultTargetPlatform == TargetPlatform.windows)
        ? InMemoryLocalCacheStore()
        : SqliteLocalCacheStore();
    _syncCubit = SyncCubit(
      store: widget.cacheStore ?? defaultStore,
      api: widget.syncGateway ?? SyncApiClient(),
      networkStatus: PeriodicNetworkStatusService(),
      onSyncApplied: () {
        if (!mounted) return;
        _bookingBloc.add(BookingLoadMyRequested(widget.session.accessToken));
      },
      initialState: widget.initialSyncState,
    );
    if (!isApplier) {
      _refreshUnreadNotifications();
      if (widget.session.user.role == UserRole.patient ||
          widget.session.user.role == UserRole.doctor) {
        _syncCubit.startListening(widget.session.accessToken);
      }
    }
    if (widget.session.user.role == UserRole.patient) {
      _loadMyProfile();
    }
    if (widget.session.user.role == UserRole.facilityAdmin ||
        widget.session.user.role == UserRole.checkInStaff) {
      _loadMyFacility();
    }
  }

  Future<void> _openEditProfile() async {
    final updated = await Navigator.of(context).push<UserProfile>(
      MaterialPageRoute<UserProfile>(
        builder: (_) => EditProfileScreen(
          accessToken: widget.session.accessToken,
          role: widget.session.user.role,
          gateway: _userProfileApi,
        ),
      ),
    );
    if (updated != null && mounted) {
      setState(() => _editedProfile = updated);
    }
  }

  Future<void> _loadMyProfile() async {
    try {
      final profile = await _userProfileApi.getMyProfile(
        accessToken: widget.session.accessToken,
      );
      if (!mounted) return;
      setState(() => _editedProfile = profile);
    } catch (_) {}
  }

  Future<void> _loadMyFacility() async {
    try {
      final res = await http.get(
        Uri.parse('${ApiConfig.baseUrl}/facilities/my-facility'),
        headers: {'Authorization': 'Bearer ${widget.session.accessToken}'},
      );
      if (res.statusCode >= 200 && res.statusCode < 300) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        final facility = (data['facility'] as Map<String, dynamic>?) ?? data;
        final id = facility['facilityId'] as String?;
        if (mounted && id != null && id.isNotEmpty) {
          setState(() => _myFacilityId = id);
        }
      }
    } catch (_) {}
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

  Future<void> _openReschedule(AppointmentItem appt) async {
    final tomorrow = toEatTime(DateTime.now().toUtc())
        .add(const Duration(days: 1));
    final dateYmd =
        '${tomorrow.year}-${tomorrow.month.toString().padLeft(2, '0')}-${tomorrow.day.toString().padLeft(2, '0')}';

    List<TimeSlotItem> slots = const [];
    String? initialError;
    try {
      slots = await _bookingApi.getDoctorSlots(
        accessToken: widget.session.accessToken,
        doctorId: appt.doctorId,
        dateYmd: dateYmd,
      );
    } catch (e) {
      initialError = errorMessageOf(e);
    }

    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SlotBookingScreen(
          isReschedule: true,
          showVisitTypeSelector: false,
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
          initialDateYmd: dateYmd,
          errorMessage: initialError,
          onLoadSlots: (d) => _bookingApi.getDoctorSlots(
            accessToken: widget.session.accessToken,
            doctorId: appt.doctorId,
            dateYmd: d,
          ),
          onConfirmBooking: (slot, _) async {
            await _bookingApi.requestReschedule(
              accessToken: widget.session.accessToken,
              appointmentId: appt.appointmentId,
              newSlotId: slot.slotId,
            );
            if (!mounted) return;
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text(
                    'Reschedule request sent. The doctor will review and approve it.',
                  ),
                  duration: Duration(seconds: 4),
                ),
              );
            }
            if (!mounted) return;
            _bookingBloc.add(
              BookingLoadMyRequested(widget.session.accessToken),
            );
            if (!mounted) return;
            setState(() => _selectedIndex = 1);
          },
        ),
      ),
    );
  }

  String _uuidV4() {
    final rng = Random.secure();
    final bytes = List<int>.generate(16, (_) => rng.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    String hex(int b) => b.toRadixString(16).padLeft(2, '0');
    return '${hex(bytes[0])}${hex(bytes[1])}${hex(bytes[2])}${hex(bytes[3])}-'
        '${hex(bytes[4])}${hex(bytes[5])}-'
        '${hex(bytes[6])}${hex(bytes[7])}-'
        '${hex(bytes[8])}${hex(bytes[9])}-'
        '${hex(bytes[10])}${hex(bytes[11])}${hex(bytes[12])}${hex(bytes[13])}${hex(bytes[14])}${hex(bytes[15])}';
  }

  Future<void> _openSlotBooking(
    FacilitySummary facility,
    DoctorSummary doctor,
  ) async {
    final tomorrow = toEatTime(DateTime.now().toUtc())
        .add(const Duration(days: 1));
    final dateYmd =
        '${tomorrow.year}-${tomorrow.month.toString().padLeft(2, '0')}-${tomorrow.day.toString().padLeft(2, '0')}';

    List<TimeSlotItem> slots = const [];
    List<DependentItem> dependents = const [];
    String? initialError;
    try {
      slots = await _bookingApi.getDoctorSlots(
        accessToken: widget.session.accessToken,
        doctorId: doctor.doctorId,
        dateYmd: dateYmd,
      );
    } catch (e) {
      initialError = errorMessageOf(e);
    }
    try {
      dependents = await _bookingApi.getMyDependents(
        accessToken: widget.session.accessToken,
      );
    } catch (_) {}

    var selectedVisitType = 'INITIAL';
    String? selectedDependentId;
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SlotBookingScreen(
          facility: facility,
          doctor: doctor,
          slots: slots,
          dependents: dependents,
          initialDateYmd: dateYmd,
          errorMessage: initialError,
          onVisitTypeChanged: (v) => selectedVisitType = v,
          onDependentChanged: (id) => selectedDependentId = id,
          onAddDependent: ({
            required fullName,
            required dateOfBirth,
            required relationship,
            gender,
          }) => _bookingApi.createDependent(
            accessToken: widget.session.accessToken,
            fullName: fullName,
            dateOfBirth: dateOfBirth,
            relationship: relationship,
            gender: gender,
          ),
          onLoadSlots: (d) => _bookingApi.getDoctorSlots(
            accessToken: widget.session.accessToken,
            doctorId: doctor.doctorId,
            dateYmd: d,
          ),
          onJoinWaitlist: (reason) async {
            await _bookingApi.joinWaitlist(
              accessToken: widget.session.accessToken,
              doctorId: doctor.doctorId,
              facilityId: facility.facilityId,
              visitType: selectedVisitType,
              reasonForVisit: reason,
            );
            _bookingBloc.add(
              BookingLoadMyRequested(widget.session.accessToken),
            );
          },
          onConfirmBooking: (slot, reason) async {
            final key = _uuidV4();
            try {
              await _bookingApi.createAppointment(
                accessToken: widget.session.accessToken,
                doctorId: doctor.doctorId,
                facilityId: facility.facilityId,
                slotId: slot.slotId,
                idempotencyKey: key,
                visitType: selectedVisitType,
                reasonForVisit: reason,
                dependentId: selectedDependentId,
              );
              if (!mounted) return;
              _bookingBloc.add(
                BookingLoadMyRequested(widget.session.accessToken),
              );
              if (!mounted) return;
              setState(() => _selectedIndex = 1);
            } on SocketException {
              await _queueOfflineBooking(
                key: key,
                doctorId: doctor.doctorId,
                facilityId: facility.facilityId,
                slotId: slot.slotId,
                visitType: selectedVisitType,
                reason: reason,
                dependentId: selectedDependentId,
              );
            } on http.ClientException {
              await _queueOfflineBooking(
                key: key,
                doctorId: doctor.doctorId,
                facilityId: facility.facilityId,
                slotId: slot.slotId,
                visitType: selectedVisitType,
                reason: reason,
                dependentId: selectedDependentId,
              );
            }
          },
        ),
      ),
    );
  }

  Future<void> _queueOfflineBooking({
    required String key,
    required String doctorId,
    required String facilityId,
    required String slotId,
    required String visitType,
    required String reason,
    String? dependentId,
  }) async {
    await _syncCubit.setOnline(false);
    await _syncCubit.enqueueOfflineAction(
      idempotencyKey: key,
      actionType: 'BOOKING_DRAFT',
      payload: {
        'doctorId': doctorId,
        'facilityId': facilityId,
        'slotId': slotId,
        'visitType': visitType,
        if (reason.isNotEmpty) 'reasonForVisit': reason,
        if (dependentId != null && dependentId.isNotEmpty)
          'dependentId': dependentId,
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.session.user.role == UserRole.applier) {
      return ApplierShellScreen(
        session: widget.session,
        facilityApplicationGateway: _facilityApplicationApi,
        userProfileGateway: _userProfileApi,
      );
    }

    final settings = context.watch<AppSettingsCubit>().state;
    final s = AppStrings(settings.language);
    final t = Theme.of(context).textTheme;
    final c = context.colors;
    final discState = _discoveryBloc.state;
    final firstFacilityId =
        (discState is DiscoveryLoaded && discState.facilities.isNotEmpty)
        ? discState.facilities.first.facilityId
        : '00000000-0000-0000-0000-000000000000';
    final assignedFacilityId = _myFacilityId ?? firstFacilityId;

    Widget buildProfileTab() {
      if (widget.session.user.role == UserRole.doctor) {
        return DoctorProfileEditorScreen(
          key: ValueKey(_doctorProfileRevision),
          accessToken: widget.session.accessToken,
          email: widget.session.user.email,
          api: _doctorMgmtApi,
          onSignOut: () =>
              context.read<AuthBloc>().add(const AuthLogoutRequested()),
          onProfileChanged: () {
            if (mounted) {
              setState(() => _doctorProfileRevision++);
            }
          },
        );
      }
      final edited = _editedProfile;
      final displayName = (edited?.fullName?.trim().isNotEmpty ?? false)
          ? edited!.fullName!
          : widget.session.user.email;
      final displayPhone = edited?.phoneE164 ?? widget.session.user.phoneE164;
      final displayEmail = edited?.email ?? widget.session.user.email;
      final photoUrl = edited?.profilePictureUrl;
      return ListView(
        padding: const EdgeInsets.all(Space.s16),
        children: [
          StitchCard(
            child: Row(
              children: [
                if (photoUrl != null && photoUrl.isNotEmpty)
                  ClipOval(
                    child: SizedBox.square(
                      dimension: 56,
                      child: Image.network(
                        photoUrl,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) =>
                            StitchAvatar(name: displayName, size: 56),
                      ),
                    ),
                  )
                else
                  StitchAvatar(name: displayName, size: 56),
                const SizedBox(width: Space.s16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(displayName, style: t.titleSmall),
                      if (displayPhone != null &&
                          displayPhone.trim().isNotEmpty) ...[
                        const SizedBox(height: Space.s4),
                        Text(
                          displayPhone,
                          style: t.bodySmall?.copyWith(
                            color: c.text2,
                            fontFeatures: AppType.tabular,
                          ),
                        ),
                      ],
                      const SizedBox(height: Space.s4),
                      Text(
                        displayEmail,
                        style: t.bodySmall?.copyWith(color: c.text3),
                      ),
                      const SizedBox(height: Space.s8),
                      StitchStatusBadge(
                        label: widget.session.user.role.displayName,
                        tone: StitchBadgeTone.info,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: Space.s12),
          FilledButton.icon(
            onPressed: _openEditProfile,
            icon: const Icon(Icons.edit_outlined),
            label: const Text('Edit Profile'),
          ),
          const SizedBox(height: Space.s16),
          StitchCard(
            padding: const EdgeInsets.symmetric(vertical: Space.s4),
            child: Column(
              children: [
                if (widget.session.user.role == UserRole.facilityAdmin) ...[
                  ListTile(
                    leading: const Icon(Icons.settings_outlined),
                    title: const Text('Facility profile'),
                    trailing: const Icon(Icons.chevron_right_outlined),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => Scaffold(
                          appBar: AppBar(
                            title: const Text('Facility profile'),
                            actions: const [MediConnectThemeToggle()],
                          ),
                          body: SafeArea(
                            child: FacilitySettingsScreen(
                              accessToken: widget.session.accessToken,
                              facilityId: assignedFacilityId,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const Divider(height: 1),
                ],
                ListTile(
                  leading: const Icon(Icons.settings_outlined),
                  title: const Text('Settings'),
                  subtitle: const Text('Calendar, language, and accessibility'),
                  trailing: const Icon(Icons.chevron_right_outlined),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const SettingsScreen(),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: Space.s24),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              backgroundColor: c.errorContainer,
              foregroundColor: c.onErrorContainer,
              side: BorderSide(color: c.danger),
            ),
            onPressed: () =>
                context.read<AuthBloc>().add(const AuthLogoutRequested()),
            icon: const Icon(Icons.logout_outlined),
            label: Text(s.signOut),
          ),
        ],
      );
    }

    final role = widget.session.user.role;
    final tabs = <({NavigationDestination nav, Widget Function() build})>[
      if (role == UserRole.checkInStaff)
        (
          nav: const NavigationDestination(
            icon: Icon(Icons.qr_code_scanner_outlined),
            label: 'Check-In',
          ),
          build: () => StaffCheckInScreen(
            accessToken: widget.session.accessToken,
            api: _checkInApi,
            facilityId: assignedFacilityId,
          ),
        )
      else if (role == UserRole.doctor) ...[
        (
          nav: const NavigationDestination(
            icon: Icon(Icons.dashboard_outlined),
            label: 'Dashboard',
          ),
          build: () => DoctorDashboardScreen(
            accessToken: widget.session.accessToken,
            bookingApi: _bookingApi,
            doctorApi: _doctorMgmtApi,
            onOpenRequests: () => setState(() => _selectedIndex = 1),
            onOpenSchedule: () => setState(() => _selectedIndex = 3),
            onOpenRescheduleRequests: () => setState(() => _selectedIndex = 0),
          ),
        ),
        (
          nav: const NavigationDestination(
            icon: Icon(Icons.fact_check_outlined),
            label: 'Requests',
          ),
          build: () => StaffApprovalsScreen(
            accessToken: widget.session.accessToken,
            api: _bookingApi,
          ),
        ),
        (
          nav: const NavigationDestination(
            icon: Icon(Icons.queue_outlined),
            label: 'Queue',
          ),
          build: () => DoctorAppointmentQueueScreen(
            accessToken: widget.session.accessToken,
            api: _bookingApi,
          ),
        ),
        (
          nav: const NavigationDestination(
            icon: Icon(Icons.schedule_outlined),
            label: 'Schedule',
          ),
          build: () => DoctorScheduleScreen(
            accessToken: widget.session.accessToken,
            doctorId: widget.session.user.userId,
            api: _scheduleApi,
            bookingApi: _bookingApi,
            managementApi: _doctorMgmtApi,
          ),
        ),
      ] else if (role == UserRole.facilityAdmin) ...[
        (
          nav: const NavigationDestination(
            icon: Icon(Icons.monitor_heart_outlined),
            label: 'Monitor',
          ),
          build: () =>
              FacilityMonitorScreen(accessToken: widget.session.accessToken),
        ),
        (
          nav: const NavigationDestination(
            icon: Icon(Icons.medical_services_outlined),
            label: 'Staff',
          ),
          build: () => FacilityDoctorsScreen(
            accessToken: widget.session.accessToken,
            facilityId: assignedFacilityId,
            api: _doctorMgmtApi,
            scheduleApi: _scheduleApi,
          ),
        ),
        (
          nav: const NavigationDestination(
            icon: Icon(Icons.domain_outlined),
            label: 'Departments',
          ),
          build: () => DepartmentManagementScreen(
            accessToken: widget.session.accessToken,
            facilityId: assignedFacilityId,
          ),
        ),
        (
          nav: const NavigationDestination(
            icon: Icon(Icons.analytics_outlined),
            label: 'Reports',
          ),
          build: () => FacilityReportsScreen(
            accessToken: widget.session.accessToken,
            facilityId: assignedFacilityId,
            api: _reportApi,
          ),
        ),
      ] else if (role == UserRole.systemAdmin) ...[
        (
          nav: const NavigationDestination(
            icon: Icon(Icons.business_outlined),
            label: 'Facilities',
          ),
          build: () => SystemAdminFacilitiesScreen(
            accessToken: widget.session.accessToken,
          ),
        ),
        (
          nav: NavigationDestination(
            icon: const Icon(Icons.assignment_outlined),
            label: s.isAm ? 'ማመልከቻዎች' : 'Applications',
          ),
          build: () => AdminFacilityApplicationsScreen(
            accessToken: widget.session.accessToken,
            gateway: _facilityApplicationApi,
          ),
        ),
        (
          nav: const NavigationDestination(
            icon: Icon(Icons.analytics_outlined),
            label: 'Reports',
          ),
          build: () => FacilityReportsScreen(
            accessToken: widget.session.accessToken,
            facilityId: firstFacilityId,
            facilities: discState is DiscoveryLoaded
                ? discState.facilities
                : null,
            api: _reportApi,
          ),
        ),
      ] else ...[
        (
          nav: NavigationDestination(
            icon: const Icon(Icons.local_hospital_outlined),
            label: s.homeTab,
          ),
          build: () => DiscoveryScreen(
            onSelectDoctor: _openSlotBooking,
            onOpenBookings: () => setState(() => _selectedIndex = 1),
            patientName: _editedProfile?.firstName,
          ),
        ),
        (
          nav: NavigationDestination(
            icon: const Icon(Icons.calendar_today_outlined),
            label: s.bookingsTab,
          ),
          build: () => BookingsScreen(
            onBookAppointment: () => setState(() => _selectedIndex = 0),
            onBrowseFacilities: () => setState(() => _selectedIndex = 0),
            onRefresh: () => _bookingBloc.add(
              BookingLoadMyRequested(widget.session.accessToken),
            ),
            onCancelAppointment: (appt) => _bookingBloc.add(
              BookingCancelRequested(
                accessToken: widget.session.accessToken,
                appointmentId: appt.appointmentId,
              ),
            ),
            onRescheduleAppointment: _openReschedule,
            onSubmitReview: (appt, rating, comment) => _bookingBloc.add(
              BookingReviewRequested(
                accessToken: widget.session.accessToken,
                appointmentId: appt.appointmentId,
                rating: rating,
                comment: comment,
              ),
            ),
            onOpenTicket: (appt) => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => QrTicketScreen(appointment: appt),
              ),
            ),
            onPayDeposit: (appt) => Navigator.of(context)
                .push<bool>(
                  MaterialPageRoute<bool>(
                    builder: (_) => PaymentScreen(
                      accessToken: widget.session.accessToken,
                      appointmentId: appt.appointmentId,
                      amountEtb: appt.depositAmountEtb ?? 0,
                      referenceCode: appt.referenceCode,
                    ),
                  ),
                )
                .then((paid) {
                  if (paid == true) {
                    _bookingBloc.add(
                      BookingLoadMyRequested(widget.session.accessToken),
                    );
                  }
                }),
            onAcceptWaitlistOffer: (entry) => _bookingBloc.add(
              BookingWaitlistAcceptRequested(
                accessToken: widget.session.accessToken,
                waitlistId: entry.waitlistId,
              ),
            ),
            onDeclineWaitlistOffer: (entry) => _bookingBloc.add(
              BookingWaitlistDeclineRequested(
                accessToken: widget.session.accessToken,
                waitlistId: entry.waitlistId,
              ),
            ),
            onLeaveWaitlist: (entry) => _bookingBloc.add(
              BookingWaitlistLeaveRequested(
                accessToken: widget.session.accessToken,
                waitlistId: entry.waitlistId,
              ),
            ),
            onLoadQueueStatus: (appt) => _bookingApi.getQueueStatus(
              accessToken: widget.session.accessToken,
              appointmentId: appt.appointmentId,
            ),
          ),
        ),
      ],
      (
        nav: NavigationDestination(
          icon: const Icon(Icons.person_outline),
          label: s.profileTab,
        ),
        build: buildProfileTab,
      ),
    ];

    final activeIndex = _selectedIndex.clamp(0, tabs.length - 1);
    final destinations = tabs.map((e) => e.nav).toList();
    Widget bodyContent() => tabs[activeIndex].build();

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
              SyncStatusBanner(
                compact: constraints.maxHeight < 420,
                onSyncNow: () => _syncCubit.syncNow(widget.session.accessToken),
              ),
              Expanded(
                child: AnimatedSwitcher(
                  duration: AppMotion.fast,
                  switchInCurve: AppMotion.ease,
                  switchOutCurve: AppMotion.ease,
                  layoutBuilder: (currentChild, previousChildren) => Stack(
                    alignment: Alignment.topCenter,
                    fit: StackFit.expand,
                    children: [...previousChildren, ?currentChild],
                  ),
                  child: KeyedSubtree(
                    key: ValueKey(activeIndex),
                    child: bodyContent(),
                  ),
                ),
              ),
            ],
          );
          return Scaffold(
            appBar: AppBar(
              title: const HomeShellAppBarTitle(),
              actions: [
                Padding(
                  padding: const EdgeInsets.only(right: Space.s8),
                  child: const MediConnectThemeToggle(),
                ),
                Padding(
                  padding: const EdgeInsets.only(right: Space.s8),
                  child: StitchIconButton(
                    icon: Icons.notifications_outlined,
                    tooltip: 'Notifications',
                    showUnreadDot: _hasUnreadNotifications,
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
                    visualSize: 36,
                    iconSize: 18,
                  ),
                ),
              ],
            ),
            body: SafeArea(
              child: isExpanded
                  ? Row(
                      children: [
                        Material(
                          color: c.surface1,
                          child: SizedBox(
                            width: 240,
                            // ListView (not Column) so the rail scrolls
                            // instead of overflowing at large text scales
                            // or in short landscape viewports.
                            child: ListView(
                              padding: const EdgeInsets.all(Space.s12),
                              children: [
                                for (var i = 0; i < destinations.length; i++)
                                  Padding(
                                    padding: const EdgeInsets.only(
                                      bottom: Space.s4,
                                    ),
                                    child: ListTile(
                                      selected: i == activeIndex,
                                      leading: destinations[i].icon,
                                      title: Text(destinations[i].label),
                                      onTap: () =>
                                          setState(() => _selectedIndex = i),
                                    ),
                                  ),
                              ],
                            ),
                          ),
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
                    child: CurvedNavigationBar(
                      index: activeIndex,
                      height: 60,
                      color: c.surface1,
                      buttonBackgroundColor: c.brand,
                      backgroundColor: Colors.transparent,
                      animationCurve: AppMotion.ease,
                      animationDuration: AppMotion.medium,
                      items: [
                        for (var i = 0; i < destinations.length; i++)
                          Semantics(
                            label: destinations[i].label,
                            button: true,
                            child: Tooltip(
                              message: destinations[i].label,
                              child: IconTheme(
                                data: IconThemeData(
                                  color: i == activeIndex ? c.onBrand : c.text2,
                                  size: 24,
                                ),
                                child: destinations[i].icon,
                              ),
                            ),
                          ),
                      ],
                      onTap: (i) => setState(() => _selectedIndex = i),
                    ),
                  ),
          );
        },
      ),
    );
  }
}
