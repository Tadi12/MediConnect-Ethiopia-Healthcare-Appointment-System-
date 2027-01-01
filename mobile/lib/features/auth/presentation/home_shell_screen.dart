import 'dart:async';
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
import '../../../core/services/payment_deep_link_service.dart';
import '../../../core/services/voice_command_parser.dart';
import '../../../core/utils/app_haptics.dart';
import '../../../core/utils/ethiopian_calendar.dart';
import '../../../design/mediconnect_logo.dart';
import '../../../design/stitch_widgets.dart';
import '../../../design/tokens.dart';
import '../../applier/presentation/applier_shell_screen.dart';
import '../../booking/data/appointment_actions_api_client.dart';
import '../../booking/data/booking_api_client.dart';
import '../../booking/domain/booking_models.dart';
import '../../booking/presentation/booking_bloc.dart';
import '../../booking/presentation/bookings_screen.dart';
import '../../booking/presentation/doctor_appointment_queue_screen.dart';
import '../../booking/presentation/payment_screen.dart';
import '../../booking/presentation/facility_monitor_screen.dart';
import '../../booking/presentation/qr_ticket_screen.dart';
import '../../booking/presentation/reschedule_requests_screen.dart';
import '../../booking/presentation/slot_booking_screen.dart';
import '../../booking/presentation/video_call_screen.dart';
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
import '../data/user_profile_api_client.dart';
import '../domain/auth_models.dart';
import '../domain/user_profile.dart';
import 'auth_bloc.dart';
import 'change_password_screen.dart';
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
          return Row(
            mainAxisSize: MainAxisSize.min,
            children: const [
              MediConnectLogo(size: 24),
              SizedBox(width: Space.s8),
              Flexible(child: FitText('MediConnect')),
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
    this.receptionGateway,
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
    this.initialIndex = 0,
  });

  final AuthSession session;
  final DiscoveryGateway? discoveryGateway;
  final BookingGateway? bookingGateway;
  final ReceptionGateway? receptionGateway;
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
  final int initialIndex;

  @override
  State<HomeShellScreen> createState() => _HomeShellScreenState();
}

class _HomeShellScreenState extends State<HomeShellScreen> {
  late int _selectedIndex;
  late final DiscoveryBloc _discoveryBloc;
  late final BookingBloc _bookingBloc;
  late final BookingGateway _bookingApi;
  ReceptionGateway? _receptionApi;
  PatientAppointmentActionsGateway? _patientActionsApi;
  DoctorConsultationGateway? _consultationApi;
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
  StreamSubscription<VoiceCommandAction>? _voiceSub;

  @override
  void initState() {
    super.initState();
    _selectedIndex = widget.initialIndex;
    final isApplier = widget.session.user.role == UserRole.applier;
    _discoveryBloc = DiscoveryBloc(
      api: widget.discoveryGateway ?? DiscoveryApiClient(),
    );
    if (!isApplier) {
      _discoveryBloc.add(const DiscoveryLoadRequested());
    }
    _bookingApi = widget.bookingGateway ?? BookingApiClient();
    _receptionApi =
        widget.receptionGateway ??
        (_bookingApi is ReceptionGateway
            ? _bookingApi as ReceptionGateway
            : null);
    _patientActionsApi = _bookingApi is PatientAppointmentActionsGateway
        ? _bookingApi as PatientAppointmentActionsGateway
        : null;
    _consultationApi = _bookingApi is DoctorConsultationGateway
        ? _bookingApi as DoctorConsultationGateway
        : null;
    _bookingBloc = BookingBloc(api: _bookingApi);
    PaymentResultSignal.revision.addListener(_onPaymentResultUpdated);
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
    if (!isApplier && widget.session.user.role != UserRole.doctor) {
      _loadMyProfile();
    }
    if (widget.session.user.role == UserRole.facilityAdmin ||
        widget.session.user.role == UserRole.checkInStaff) {
      _loadMyFacility();
    }
    _voiceSub = VoiceCommandBus.stream.listen(_handleVoiceCommand);
  }

  void _handleVoiceCommand(VoiceCommandAction action) {
    if (!mounted) return;
    final settings = context.read<AppSettingsCubit>().state;
    if (!settings.voiceAssistance) return;
    final role = widget.session.user.role;
    Navigator.of(context).popUntil((route) => route.isFirst);
    switch (action.type) {
      case VoiceActionType.openExplore:
        if (!settings.voiceNavigation) return;
        setState(() => _selectedIndex = 0);
      case VoiceActionType.openAppointments:
        if (!settings.voiceNavigation) return;
        if (role == UserRole.patient || role == UserRole.doctor) {
          setState(() => _selectedIndex = 1);
        }
      case VoiceActionType.openProfile:
        if (!settings.voiceNavigation) return;
        setState(() => _selectedIndex = 99);
      case VoiceActionType.openNotifications:
        if (!settings.voiceNavigation) return;
        _openNotifications();
      case VoiceActionType.openSettings:
        if (!settings.voiceNavigation) return;
        Navigator.of(
          context,
        ).push(MaterialPageRoute<void>(builder: (_) => const SettingsScreen()));
      case VoiceActionType.search:
        if (!settings.voiceSearch) return;
        if (role == UserRole.patient) {
          _discoveryBloc.add(DiscoveryLoadRequested(query: action.searchQuery));
          setState(() => _selectedIndex = 0);
        }
    }
  }

  Future<void> _openNotifications() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => NotificationsScreen(
          accessToken: widget.session.accessToken,
          api: _notificationApi,
        ),
      ),
    );
    _refreshUnreadNotifications();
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

  Future<void> _reloadBookings() async {
    final done = _bookingBloc.stream.firstWhere(
      (next) => next is BookingLoaded || next is BookingFailure,
    );
    _bookingBloc.add(BookingLoadMyRequested(widget.session.accessToken));
    try {
      await done.timeout(const Duration(seconds: 15));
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

  void _onPaymentResultUpdated() {
    if (!mounted) return;
    setState(() => _selectedIndex = 1);
    _bookingBloc.add(BookingLoadMyRequested(widget.session.accessToken));
  }

  Future<void> _openPayment(AppointmentItem appt) async {
    final amount = appt.depositAmountEtb ?? 0;
    await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => PaymentScreen(
          accessToken: widget.session.accessToken,
          appointmentId: appt.appointmentId,
          amountEtb: amount,
          referenceCode: appt.referenceCode,
          bookingApi: _bookingApi,
        ),
      ),
    );
    if (!mounted) return;
    setState(() => _selectedIndex = 1);
    _bookingBloc.add(BookingLoadMyRequested(widget.session.accessToken));
  }

  @override
  void dispose() {
    PaymentResultSignal.revision.removeListener(_onPaymentResultUpdated);
    _voiceSub?.cancel();
    _discoveryBloc.close();
    _bookingBloc.close();
    _syncCubit.close();
    super.dispose();
  }

  void _openVideoCall(AppointmentItem appt) {
    final api = _bookingApi;
    if (api is! VideoCallGateway) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Video calling is not available.')),
      );
      return;
    }
    final videoApi = api as VideoCallGateway;
    final isDoctor = widget.session.user.role == UserRole.doctor;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => VideoCallScreen(
          accessToken: widget.session.accessToken,
          appointmentId: appt.appointmentId,
          gateway: videoApi,
          remoteLabel: isDoctor
              ? (appt.patientName ?? 'Patient')
              : (appt.doctorName ?? 'Doctor'),
        ),
      ),
    );
  }

  Future<void> _openReschedule(AppointmentItem appt) async {
    final isInstant = (appt.approvalPolicy ?? 'MANUAL') == 'AUTO_CONFIRM';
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
          rescheduleAlreadyPaid:
              appt.depositPaid || appt.status == 'Confirmed',
          rescheduleIsInstant: isInstant,
          showVisitTypeSelector: false,
          facility: FacilitySummary(
            facilityId: appt.facilityId,
            name: 'Reschedule appointment',
            facilityType: '',
            city: '',
            address: appt.referenceCode,
            approvalPolicy: appt.approvalPolicy ?? 'MANUAL',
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
            final reason = await _askRescheduleReason();
            if (reason == null || !mounted) return;
            var allowanceText = '';
            if (_patientActionsApi != null) {
              final result = await _patientActionsApi!
                  .requestRescheduleWithReason(
                    accessToken: widget.session.accessToken,
                    appointmentId: appt.appointmentId,
                    newSlotId: slot.slotId,
                    reason: reason,
                  );
              final allowance = result['allowance'];
              if (allowance is Map<String, dynamic>) {
                allowanceText =
                    ' Requests used: ${allowance['used']} of ${allowance['max']}.';
              }
            } else {
              await _bookingApi.requestReschedule(
                accessToken: widget.session.accessToken,
                appointmentId: appt.appointmentId,
                newSlotId: slot.slotId,
              );
            }
            if (!mounted) return;
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    isInstant
                        ? 'Appointment rescheduled.$allowanceText'
                        : 'Reschedule request sent to reception for review.$allowanceText',
                  ),
                  duration: const Duration(milliseconds: 2200),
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

  Future<String?> _askRescheduleReason() async {
    final controller = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Reschedule appointment'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLines: 2,
          decoration: InputDecoration(
            labelText: appStringsOf(context).t('Reason for reschedule'),
            hintText: 'Tell reception why you need a new time',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final value = controller.text.trim();
              if (value.isNotEmpty) Navigator.pop(dialogContext, value);
            },
            child: const Text('Send request'),
          ),
        ],
      ),
    );
    controller.dispose();
    return reason;
  }

  Future<void> _confirmCancel(AppointmentItem appt) async {
    final controller = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Cancel appointment?'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLines: 2,
          decoration: InputDecoration(
            labelText: appStringsOf(context).t('Reason (optional)'),
            hintText: 'Tell the facility why you are cancelling',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Keep appointment'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.pop(dialogContext, controller.text.trim()),
            child: const Text('Cancel appointment'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (reason == null || !mounted) return;
    _bookingBloc.add(
      BookingCancelRequested(
        accessToken: widget.session.accessToken,
        appointmentId: appt.appointmentId,
        reason: reason.isEmpty ? null : reason,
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

    await _openNewBookingScreen(
      facility: facility,
      doctor: doctor,
      dateYmd: dateYmd,
      slots: slots,
      dependents: dependents,
      initialError: initialError,
    );
  }

  Future<void> _openNewBookingScreen({
    required FacilitySummary facility,
    required DoctorSummary doctor,
    required String dateYmd,
    required List<TimeSlotItem> slots,
    required List<DependentItem> dependents,
    String initialVisitType = 'INITIAL',
    String? initialDependentId,
    String? initialSlotId,
    String? initialError,
  }) async {
    var selectedVisitType = initialVisitType;
    var selectedConsultationMode = 'IN_PERSON';
    String? selectedDependentId = initialDependentId;
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SlotBookingScreen(
          facility: facility,
          doctor: doctor,
          slots: slots,
          dependents: dependents,
          initialDateYmd: dateYmd,
          initialVisitType: initialVisitType,
          initialDependentId: initialDependentId,
          initialSlotId: initialSlotId,
          errorMessage: initialError,
          onVisitTypeChanged: (v) => selectedVisitType = v,
          onConsultationModeChanged: (v) => selectedConsultationMode = v,
          onDependentChanged: (id) => selectedDependentId = id,
          onAddDependent:
              ({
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
              final api = _bookingApi;
              if (api is VideoCallGateway) {
                await (api as VideoCallGateway).bookConsultation(
                  accessToken: widget.session.accessToken,
                  doctorId: doctor.doctorId,
                  facilityId: facility.facilityId,
                  slotId: slot.slotId,
                  idempotencyKey: key,
                  visitType: selectedVisitType,
                  consultationMode: selectedConsultationMode,
                  reasonForVisit: reason,
                  dependentId: selectedDependentId,
                );
              } else {
                await api.createAppointment(
                  accessToken: widget.session.accessToken,
                  doctorId: doctor.doctorId,
                  facilityId: facility.facilityId,
                  slotId: slot.slotId,
                  idempotencyKey: key,
                  visitType: selectedVisitType,
                  reasonForVisit: reason,
                  dependentId: selectedDependentId,
                );
              }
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

  Future<void> _openRebook(AppointmentItem appt) async {
    final rootNavigator = Navigator.of(context, rootNavigator: true);
    final loadingRoute = DialogRoute<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const _RebookLoadingDialog(),
    );
    rootNavigator.push(loadingRoute);

    late final _RebookSearchResult result;
    try {
      result = await _searchRebookBooking(appt);
    } finally {
      if (loadingRoute.isActive) {
        rootNavigator.removeRoute(loadingRoute);
      }
    }
    if (!mounted) return;

    await _openNewBookingScreen(
      facility: result.facility,
      doctor: result.doctor,
      dateYmd: result.dateYmd,
      slots: result.slots,
      dependents: result.dependents,
      initialVisitType: appt.visitType,
      initialDependentId: result.dependentId,
      initialSlotId: result.matchedSlotId,
      initialError: result.initialError,
    );
  }

  Future<_RebookSearchResult> _searchRebookBooking(
    AppointmentItem appt,
  ) async {
    List<DependentItem> dependents = const [];
    try {
      dependents = await _bookingApi.getMyDependents(
        accessToken: widget.session.accessToken,
      );
    } catch (_) {}

    FacilitySummary? facility;
    final discState = _discoveryBloc.state;
    if (discState is DiscoveryLoaded) {
      for (final f in discState.facilities) {
        if (f.facilityId == appt.facilityId) {
          facility = f;
          break;
        }
      }
    }
    DoctorSummary? doctor;
    try {
      final doctors = await _discoveryBloc.api.listDoctors(
        facilityId: appt.facilityId,
      );
      for (final d in doctors) {
        if (d.doctorId == appt.doctorId) {
          doctor = d;
          break;
        }
      }
    } catch (_) {}
    facility ??= FacilitySummary(
      facilityId: appt.facilityId,
      name: appt.facilityName ?? 'Facility',
      facilityType: '',
      city: '',
      address: '',
      approvalPolicy: appt.approvalPolicy ?? 'MANUAL',
      averageRating: 0,
    );
    doctor ??= DoctorSummary(
      doctorId: appt.doctorId,
      facilityId: appt.facilityId,
      fullName: appt.doctorName ?? 'Doctor',
      consultationFeeEtb: 0,
      spokenLanguages: '',
    );

    final tomorrow = toEatTime(DateTime.now().toUtc())
        .add(const Duration(days: 1));
    final startDay = DateTime(tomorrow.year, tomorrow.month, tomorrow.day);
    String ymd(DateTime d) =>
        '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

    var dateYmd = ymd(startDay);
    var slots = <TimeSlotItem>[];
    String? matchedSlotId;
    String? initialError;
    const maxDaysToCheck = 14;
    for (var offset = 0; offset < maxDaysToCheck; offset++) {
      final candidateYmd = ymd(startDay.add(Duration(days: offset)));
      try {
        final loaded = await _bookingApi.getDoctorSlots(
          accessToken: widget.session.accessToken,
          doctorId: appt.doctorId,
          dateYmd: candidateYmd,
        );
        if (offset == 0) {
          dateYmd = candidateYmd;
          slots = loaded;
        }
        final match = loaded.where(
          (s) =>
              s.isAvailable &&
              s.startTimeEat == appt.startTime &&
              s.endTimeEat == appt.endTime,
        );
        if (match.isNotEmpty) {
          dateYmd = candidateYmd;
          slots = loaded;
          matchedSlotId = match.first.slotId;
          break;
        }
      } catch (e) {
        if (offset == 0) initialError = errorMessageOf(e);
      }
    }

    final dependentId =
        appt.dependentId != null &&
            dependents.any((d) => d.dependentId == appt.dependentId)
        ? appt.dependentId
        : null;

    return _RebookSearchResult(
      facility: facility,
      doctor: doctor,
      dateYmd: dateYmd,
      slots: slots,
      dependents: dependents,
      dependentId: dependentId,
      matchedSlotId: matchedSlotId,
      initialError: initialError,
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
          onBack: () => setState(() => _selectedIndex = 0),
          onProfileChanged: () {
            if (mounted) {
              setState(() => _doctorProfileRevision++);
            }
          },
        );
      }
      final edited = _editedProfile;
      final displayName = (edited?.fullName?.trim().isNotEmpty ?? false)
          ? edited!.fullName!.trim()
          : widget.session.user.email;
      final rawPhone = edited?.phoneE164 ?? widget.session.user.phoneE164;
      final displayPhone = (rawPhone != null && rawPhone.trim().isNotEmpty)
          ? rawPhone.trim()
          : 'Not set';
      final displayEmail = edited?.email ?? widget.session.user.email;
      final displayLocation = (edited?.address?.trim().isNotEmpty ?? false)
          ? edited!.address!.trim()
          : 'Not set';
      final languageLabel = switch (settings.language) {
        AppLanguage.en => 'English',
        AppLanguage.am => 'አማርኛ',
        AppLanguage.om => 'Afaan Oromoo',
        AppLanguage.ti => 'ትግርኛ',
      };
      final photoUrl = edited?.profilePictureUrl;

      Widget infoField(String label, String value, {bool tabular = false}) {
        return Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: Space.s16,
            vertical: Space.s12,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: t.bodySmall?.copyWith(color: c.text3)),
              const SizedBox(height: Space.s4),
              Text(
                value,
                style: t.titleSmall?.copyWith(
                  color: c.text1,
                  fontFeatures: tabular ? AppType.tabular : null,
                ),
              ),
            ],
          ),
        );
      }

      final avatarWidget = (photoUrl != null && photoUrl.isNotEmpty)
          ? ClipOval(
              child: SizedBox.square(
                dimension: 88,
                child: Image.network(
                  photoUrl,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) =>
                      StitchAvatar(name: displayName, size: 88),
                ),
              ),
            )
          : StitchAvatar(name: displayName, size: 88);

      return LayoutBuilder(
        builder: (context, constraints) {
          final edge = constraints.maxWidth < 600 ? Space.s16 : Space.s24;
          return MediConnectTealPage(
            header: MediConnectTealHeader(
              centerTitle: true,
              title: s.profileTab,
              onBack: () => setState(() => _selectedIndex = 0),
              trailing: StitchIconButton(
                icon: Icons.edit_outlined,
                tooltip: s.t('Edit Profile'),
                onPressed: _openEditProfile,
                filledWhite: true,
                visualSize: 40,
                iconSize: 20,
              ),
            ),
            onRefresh: _loadMyProfile,
            bodyBackgroundColor: c.surface1,
            body: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    edge,
                    Space.s24,
                    edge,
                    Space.s32,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: Semantics(
                          button: true,
                          label: s.t('Change profile photo'),
                          child: InkWell(
                            onTap: _openEditProfile,
                            borderRadius: Radii.full,
                            child: Stack(
                              clipBehavior: Clip.none,
                              children: [
                                avatarWidget,
                                Positioned.fill(
                                  child: Align(
                                    alignment: Alignment.bottomRight,
                                    child: SizedBox.square(
                                      dimension: 32,
                                      child: DecoratedBox(
                                        decoration: BoxDecoration(
                                          color: c.brand,
                                          shape: BoxShape.circle,
                                          border: Border.all(
                                            color: c.surface1,
                                            width: 2,
                                          ),
                                        ),
                                        child: Icon(
                                          Icons.camera_alt_outlined,
                                          size: 16,
                                          color: c.onBrand,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: Space.s16),
                      Text(
                        displayName,
                        style: t.titleLarge?.copyWith(color: c.text1),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: Space.s4),
                      Text(
                        allowBreaks(displayEmail),
                        style: t.bodyMedium?.copyWith(color: c.text2),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: Space.s8),
                      Center(
                        child: StitchStatusBadge(
                          label: widget.session.user.role.displayName,
                          tone: StitchBadgeTone.info,
                        ),
                      ),
                      const SizedBox(height: Space.s24),
                      Container(
                        decoration: BoxDecoration(
                          color: c.bg,
                          borderRadius: Radii.lg,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            infoField(
                              s.t('Phone'),
                              displayPhone,
                              tabular: true,
                            ),
                            const Divider(height: 1),
                            infoField(s.t('Email'), allowBreaks(displayEmail)),
                            const Divider(height: 1),
                            if (widget.session.user.role ==
                                UserRole.patient) ...[
                              infoField(s.t('Location'), displayLocation),
                              const Divider(height: 1),
                            ],
                            infoField(s.t('Language'), languageLabel),
                          ],
                        ),
                      ),
                      const SizedBox(height: Space.s16),
                      Container(
                        padding: const EdgeInsets.symmetric(vertical: Space.s4),
                        decoration: BoxDecoration(
                          color: c.bg,
                          borderRadius: Radii.lg,
                        ),
                        child: Material(
                          type: MaterialType.transparency,
                          child: Column(
                            children: [
                              if (widget.session.user.role ==
                                  UserRole.facilityAdmin) ...[
                                ListTile(
                                  leading: Icon(
                                    Icons.business_outlined,
                                    size: 20,
                                    color: c.brand,
                                  ),
                                  title: Text(
                                    s.pick(
                                      en: 'Facility profile',
                                      am: 'የተቋም መገለጫ',
                                      om: 'Piroofaayilii dhaabbataa',
                                      ti: 'መግለጺ ትካል',
                                    ),
                                  ),
                                  trailing: const Icon(
                                    Icons.chevron_right_outlined,
                                  ),
                                  onTap: () => Navigator.of(context).push(
                                    MaterialPageRoute<void>(
                                      builder: (routeContext) {
                                        final isDark =
                                            Theme.of(routeContext).brightness ==
                                            Brightness.dark;
                                        final headerBg = isDark
                                            ? c.brandNavy
                                            : c.brand;
                                        return Scaffold(
                                          body: SafeArea(
                                            top: false,
                                            child: ColoredBox(
                                              color: headerBg,
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.stretch,
                                                children: [
                                                  MediConnectTealHeader(
                                                    centerTitle: true,
                                                    title: s.pick(
                                                      en: 'Facility profile',
                                                      am: 'የተቋም መገለጫ',
                                                      om: 'Piroofaayilii dhaabbataa',
                                                      ti: 'መግለጺ ትካል',
                                                    ),
                                                    onBack: () => Navigator.of(
                                                      routeContext,
                                                    ).maybePop(),
                                                  ),
                                                  Expanded(
                                                    child: MediConnectCurvedBody(
                                                      child: FacilitySettingsScreen(
                                                        accessToken: widget
                                                            .session
                                                            .accessToken,
                                                        facilityId:
                                                            assignedFacilityId,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                                  ),
                                ),
                                const Divider(height: 1),
                              ],
                              ListTile(
                                leading: Icon(
                                  Icons.settings_outlined,
                                  size: 20,
                                  color: c.brand,
                                ),
                                title: Text(s.t('Settings')),
                                subtitle: Text(
                                  s.pick(
                                    en: 'Calendar, language, theme, and accessibility',
                                    am: 'የቀን አቆጣጠር፣ ቋንቋ፣ ገጽታ እና ተደራሽነት',
                                    om: 'Kalandarii, afaan, bifa fi dhaqqabummaa',
                                    ti: 'ዓውደ ኣዋርሕ፣ ቋንቋ፣ መልክዕን ተበጻሕነትን',
                                  ),
                                ),
                                trailing: const Icon(
                                  Icons.chevron_right_outlined,
                                ),
                                onTap: () => Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => const SettingsScreen(),
                                  ),
                                ),
                              ),
                              const Divider(height: 1),
                              ListTile(
                                leading: Icon(
                                  Icons.lock_outline,
                                  size: 20,
                                  color: c.brand,
                                ),
                                title: Text(s.t('Change password')),
                                trailing: const Icon(
                                  Icons.chevron_right_outlined,
                                ),
                                onTap: () => Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => ChangePasswordScreen(
                                      accessToken: widget.session.accessToken,
                                    ),
                                  ),
                                ),
                              ),
                              const Divider(height: 1),
                              ListTile(
                                leading: Icon(
                                  Icons.notifications_outlined,
                                  size: 20,
                                  color: c.brand,
                                ),
                                title: Text(s.t('Notifications')),
                                trailing: const Icon(
                                  Icons.chevron_right_outlined,
                                ),
                                onTap: _openNotifications,
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: Space.s24),
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: c.errorContainer,
                          foregroundColor: c.danger,
                          elevation: 0,
                        ),
                        onPressed: () => context.read<AuthBloc>().add(
                          const AuthLogoutRequested(),
                        ),
                        icon: const Icon(Icons.logout_outlined, size: 20),
                        label: Text(s.signOut),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      );
    }

    Widget buildBookingsTab({bool historyOnly = false}) {
      return BookingsScreen(
        historyOnly: historyOnly,
        onRebook: historyOnly ? _openRebook : null,
        onBookAppointment: () => setState(() => _selectedIndex = 0),
        onBrowseFacilities: () => setState(() => _selectedIndex = 0),
        onOpenNotifications: _openNotifications,
        hasUnreadNotifications: _hasUnreadNotifications,
        onRefresh: () => _bookingBloc.add(
          BookingLoadMyRequested(widget.session.accessToken),
        ),
        onCancelAppointment: _confirmCancel,
        onRescheduleAppointment: _openReschedule,
        onPayDeposit: _openPayment,
        onJoinVideoCall: _openVideoCall,
        onSubmitReview: (appt, rating, comment) => _bookingBloc.add(
          BookingReviewRequested(
            accessToken: widget.session.accessToken,
            appointmentId: appt.appointmentId,
            rating: rating,
            comment: comment,
          ),
        ),
        onOpenTicket: (appt) {
          if (!appt.canShowQrTicket) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  'Payment is required before the QR ticket can be shown.',
                ),
              ),
            );
            return;
          }
          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => QrTicketScreen(appointment: appt),
            ),
          );
        },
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
      );
    }

    final role = widget.session.user.role;
    final tabs = <({NavigationDestination nav, Widget Function() build})>[
      if (role == UserRole.checkInStaff) ...[
        (
          nav: NavigationDestination(
            icon: const Icon(Icons.qr_code_scanner_outlined),
            label: s.t('Check-in'),
          ),
          build: () => StaffCheckInScreen(
            accessToken: widget.session.accessToken,
            api: _checkInApi,
            facilityId: assignedFacilityId,
            onOpenNotifications: _openNotifications,
            hasUnreadNotifications: _hasUnreadNotifications,
          ),
        ),
        (
          nav: NavigationDestination(
            icon: const Icon(Icons.fact_check_outlined),
            label: s.t('Requests'),
          ),
          build: () => StaffApprovalsScreen(
            accessToken: widget.session.accessToken,
            api: _bookingApi,
            receptionApi: _receptionApi,
            onOpenNotifications: _openNotifications,
            hasUnreadNotifications: _hasUnreadNotifications,
          ),
        ),
        (
          nav: NavigationDestination(
            icon: const Icon(Icons.schedule_outlined),
            label: s.pick(
              en: 'Reschedules',
              am: 'የቀጠሮ መቀየሪያዎች',
              om: 'Jijjiirraa yeroo',
              ti: 'ምቕያር ቆጸራ',
            ),
          ),
          build: () => RescheduleRequestsScreen(
            accessToken: widget.session.accessToken,
            receptionApi: _receptionApi!,
          ),
        ),
      ] else if (role == UserRole.doctor) ...[
        (
          nav: NavigationDestination(
            icon: const Icon(Icons.dashboard_outlined),
            label: s.t('Dashboard'),
          ),
          build: () => DoctorDashboardScreen(
            accessToken: widget.session.accessToken,
            bookingApi: _bookingApi,
            doctorApi: _doctorMgmtApi,
            onOpenRequests: () => setState(() => _selectedIndex = 1),
            onOpenSchedule: () => setState(() => _selectedIndex = 2),
            onOpenRescheduleRequests: () => setState(() => _selectedIndex = 1),
            onOpenNotifications: _openNotifications,
            hasUnreadNotifications: _hasUnreadNotifications,
          ),
        ),
        (
          nav: NavigationDestination(
            icon: const Icon(Icons.queue_outlined),
            label: s.t('Queue'),
          ),
          build: () => DoctorAppointmentQueueScreen(
            accessToken: widget.session.accessToken,
            api: _bookingApi,
            consultationApi: _consultationApi,
            onJoinVideoCall: _openVideoCall,
            onOpenNotifications: _openNotifications,
            hasUnreadNotifications: _hasUnreadNotifications,
          ),
        ),
        (
          nav: NavigationDestination(
            icon: const Icon(Icons.schedule_outlined),
            label: s.t('Schedule'),
          ),
          build: () => DoctorScheduleScreen(
            accessToken: widget.session.accessToken,
            doctorId: widget.session.user.userId,
            api: _scheduleApi,
            bookingApi: _bookingApi,
            managementApi: _doctorMgmtApi,
            onOpenNotifications: _openNotifications,
            hasUnreadNotifications: _hasUnreadNotifications,
          ),
        ),
      ] else if (role == UserRole.facilityAdmin) ...[
        (
          nav: NavigationDestination(
            icon: const Icon(Icons.monitor_heart_outlined),
            label: s.t('Monitor'),
          ),
          build: () => FacilityMonitorScreen(
            accessToken: widget.session.accessToken,
            onOpenNotifications: _openNotifications,
            hasUnreadNotifications: _hasUnreadNotifications,
          ),
        ),
        (
          nav: NavigationDestination(
            icon: const Icon(Icons.medical_services_outlined),
            label: s.t('Staff'),
          ),
          build: () => FacilityDoctorsScreen(
            accessToken: widget.session.accessToken,
            facilityId: assignedFacilityId,
            api: _doctorMgmtApi,
            scheduleApi: _scheduleApi,
            onOpenNotifications: _openNotifications,
            hasUnreadNotifications: _hasUnreadNotifications,
          ),
        ),
        (
          nav: NavigationDestination(
            icon: const Icon(Icons.domain_outlined),
            label: s.pick(
              en: 'Departments',
              am: 'ክፍሎች',
              om: 'Kutaalee',
              ti: 'ክፍልታት',
            ),
          ),
          build: () => DepartmentManagementScreen(
            accessToken: widget.session.accessToken,
            facilityId: assignedFacilityId,
            onOpenNotifications: _openNotifications,
            hasUnreadNotifications: _hasUnreadNotifications,
          ),
        ),
        (
          nav: NavigationDestination(
            icon: const Icon(Icons.analytics_outlined),
            label: s.t('Reports'),
          ),
          build: () => FacilityReportsScreen(
            accessToken: widget.session.accessToken,
            facilityId: assignedFacilityId,
            api: _reportApi,
            onOpenNotifications: _openNotifications,
            hasUnreadNotifications: _hasUnreadNotifications,
          ),
        ),
      ] else if (role == UserRole.systemAdmin) ...[
        (
          nav: NavigationDestination(
            icon: const Icon(Icons.business_outlined),
            label: s.t('Facilities'),
          ),
          build: () => SystemAdminFacilitiesScreen(
            accessToken: widget.session.accessToken,
            onOpenNotifications: _openNotifications,
            hasUnreadNotifications: _hasUnreadNotifications,
          ),
        ),
        (
          nav: NavigationDestination(
            icon: const Icon(Icons.assignment_outlined),
            label: s.t('Applications'),
          ),
          build: () => AdminFacilityApplicationsScreen(
            accessToken: widget.session.accessToken,
            gateway: _facilityApplicationApi,
          ),
        ),
        (
          nav: NavigationDestination(
            icon: const Icon(Icons.analytics_outlined),
            label: s.t('Reports'),
          ),
          build: () => FacilityReportsScreen(
            accessToken: widget.session.accessToken,
            facilityId: firstFacilityId,
            facilities: discState is DiscoveryLoaded
                ? discState.facilities
                : null,
            api: _reportApi,
            onOpenNotifications: _openNotifications,
            hasUnreadNotifications: _hasUnreadNotifications,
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
            onOpenNotifications: _openNotifications,
            hasUnreadNotifications: _hasUnreadNotifications,
            onRefreshBookings: _reloadBookings,
          ),
        ),
        (
          nav: NavigationDestination(
            icon: const Icon(Icons.calendar_today_outlined),
            label: s.bookingsTab,
          ),
          build: () => buildBookingsTab(),
        ),
        (
          nav: NavigationDestination(
            icon: const Icon(Icons.history_rounded),
            label: s.historyTab,
          ),
          build: () => buildBookingsTab(historyOnly: true),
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
          final isProfileTab = activeIndex == tabs.length - 1;
          final hideOuterAppBar =
              role == UserRole.patient ||
              role == UserRole.doctor ||
              role == UserRole.checkInStaff ||
              role == UserRole.facilityAdmin ||
              role == UserRole.systemAdmin ||
              isProfileTab;
          return Scaffold(
            appBar: hideOuterAppBar
                ? null
                : AppBar(
                    title: const HomeShellAppBarTitle(),
                    actions: [
                      Padding(
                        padding: const EdgeInsets.only(right: Space.s8),
                        child: StitchIconButton(
                          icon: Icons.notifications_outlined,
                          tooltip: s.t('Notifications'),
                          showUnreadDot: _hasUnreadNotifications,
                          onPressed: _openNotifications,
                          visualSize: 36,
                          iconSize: 18,
                        ),
                      ),
                    ],
                  ),
            body: SafeArea(
              top: !hideOuterAppBar,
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
                      onTap: (i) {
                        AppHaptics.selection(context);
                        setState(() => _selectedIndex = i);
                      },
                    ),
                  ),
          );
        },
      ),
    );
  }
}

class _RebookSearchResult {
  const _RebookSearchResult({
    required this.facility,
    required this.doctor,
    required this.dateYmd,
    required this.slots,
    required this.dependents,
    this.dependentId,
    this.matchedSlotId,
    this.initialError,
  });

  final FacilitySummary facility;
  final DoctorSummary doctor;
  final String dateYmd;
  final List<TimeSlotItem> slots;
  final List<DependentItem> dependents;
  final String? dependentId;
  final String? matchedSlotId;
  final String? initialError;
}

class _RebookLoadingDialog extends StatelessWidget {
  const _RebookLoadingDialog();

  @override
  Widget build(BuildContext context) {
    final s = appStringsOf(context);
    return PopScope(
      canPop: false,
      child: AlertDialog(
        content: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(strokeWidth: 2.5),
            ),
            const SizedBox(width: Space.s16),
            Flexible(child: Text(s.t('Finding a free slot...'))),
          ],
        ),
      ),
    );
  }
}
