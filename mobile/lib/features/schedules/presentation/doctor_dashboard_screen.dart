import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/utils/ethiopian_calendar.dart';
import '../../../design/skeletons.dart';
import '../../../design/stitch_widgets.dart';
import '../../../design/tokens.dart';
import '../../booking/data/booking_api_client.dart';
import '../../booking/domain/booking_models.dart';
import '../data/doctor_management_api_client.dart';
import '../../../core/utils/error_message.dart';

class DoctorDashboardScreen extends StatefulWidget {
  const DoctorDashboardScreen({
    super.key,
    required this.accessToken,
    required this.bookingApi,
    required this.doctorApi,
    required this.onOpenRequests,
    required this.onOpenSchedule,
    required this.onOpenRescheduleRequests,
    this.onOpenNotifications,
    this.hasUnreadNotifications = false,
  });

  final String accessToken;
  final BookingGateway bookingApi;
  final DoctorManagementGateway doctorApi;
  final VoidCallback onOpenRequests;
  final VoidCallback onOpenSchedule;
  final VoidCallback onOpenRescheduleRequests;
  final VoidCallback? onOpenNotifications;
  final bool hasUnreadNotifications;

  @override
  State<DoctorDashboardScreen> createState() => _DoctorDashboardScreenState();
}

class _DoctorDashboardScreenState extends State<DoctorDashboardScreen> {
  DoctorProfileDetail? _profile;
  List<AppointmentItem> _requests = const [];
  List<AppointmentItem> _appointments = const [];
  List<RescheduleRequestItem> _rescheduleRequests = const [];
  bool _loading = true;
  bool _failed = false;
  String? _actionMessage;
  int _loadGeneration = 0;

  @override
  void initState() {
    super.initState();
    _load(initial: true);
  }

  Future<T?> _tryLoad<T>(Future<T> Function() run) async {
    try {
      return await run();
    } catch (_) {
      return null;
    }
  }

  Future<void> _load({bool initial = false}) async {
    final generation = ++_loadGeneration;
    if (!initial && mounted) {
      setState(() {
        _loading = true;
        _failed = false;
      });
    }
    try {
      final values = await Future.wait<Object?>([
        _tryLoad(
          () => widget.doctorApi.getMyProfile(accessToken: widget.accessToken),
        ),
        _tryLoad(
          () =>
              widget.bookingApi.getDoctorQueue(accessToken: widget.accessToken),
        ),
        _tryLoad(
          () => widget.bookingApi.getMyAppointments(
            accessToken: widget.accessToken,
          ),
        ),
        _tryLoad(
          () => widget.bookingApi.listPendingRescheduleRequestsForDoctor(
            accessToken: widget.accessToken,
          ),
        ),
      ]);
      if (!mounted || generation != _loadGeneration) return;

      final hasPartialFailure =
          values[0] == null ||
          values[1] == null ||
          values[2] == null ||
          values[3] == null;
      setState(() {
        _profile = values[0] as DoctorProfileDetail? ?? _profile;
        _requests = values[1] as List<AppointmentItem>? ?? _requests;
        _appointments = values[2] as List<AppointmentItem>? ?? _appointments;
        _rescheduleRequests =
            values[3] as List<RescheduleRequestItem>? ?? _rescheduleRequests;
        _loading = false;
        _failed = _profile == null;
        if (_failed) {
          _actionMessage = null;
        } else if (hasPartialFailure) {
          _actionMessage = 'Some dashboard sections could not be refreshed.';
        }
      });
    } catch (_) {
      if (!mounted || generation != _loadGeneration) return;
      setState(() {
        _loading = false;
        _failed = _profile == null;
        if (_profile != null) {
          _actionMessage = 'Some dashboard sections could not be refreshed.';
        }
      });
    }
  }

  String get _today {
    final now = toEatTime(DateTime.now().toUtc());
    return '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
  }

  List<AppointmentItem> get _todaySchedule =>
      _appointments
          .where(
            (item) =>
                item.appointmentDate == _today &&
                (item.status == 'Confirmed' || item.status == 'Checked-In'),
          )
          .toList()
        ..sort((a, b) => a.startTime.compareTo(b.startTime));

  List<AppointmentItem> get _cancelledAppointments =>
      _appointments
          .where((item) => item.status == 'Cancelled')
          .toList()
        ..sort((a, b) => b.appointmentDate.compareTo(a.appointmentDate));

  Future<void> _setRequestStatus(AppointmentItem item, String status) async {
    String? reason;
    if (status == 'Rejected') {
      final controller = TextEditingController();
      reason = await showDialog<String>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Reject appointment?'),
          content: TextField(
            controller: controller,
            autofocus: true,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'Reason for rejection',
              hintText: 'Tell the patient why this request cannot be accepted',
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
              child: const Text('Reject request'),
            ),
          ],
        ),
      );
      controller.dispose();
      if (reason == null || reason.isEmpty) return;
    }

    try {
      await widget.bookingApi.updateStatus(
        accessToken: widget.accessToken,
        appointmentId: item.appointmentId,
        status: status,
        rejectionReason: reason,
      );
      if (!mounted) return;
      setState(() => _actionMessage = 'Request ${status.toLowerCase()}.');
      await _load();
    } catch (error) {
      if (!mounted) return;
      setState(() => _actionMessage = errorMessageOf(error));
    }
  }

  Future<void> _setRescheduleRequestStatus(
    RescheduleRequestItem item,
    String status,
  ) async {
    String? reason;
    if (status == 'Rejected') {
      final controller = TextEditingController();
      reason = await showDialog<String>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Reject reschedule request?'),
          content: TextField(
            controller: controller,
            autofocus: true,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'Reason for rejection',
              hintText: 'Tell the patient why this cannot be accepted',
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
              child: const Text('Reject request'),
            ),
          ],
        ),
      );
      controller.dispose();
      if (reason == null || reason.isEmpty) return;
    }

    final previous = List<RescheduleRequestItem>.from(_rescheduleRequests);
    setState(() {
      _rescheduleRequests = _rescheduleRequests
          .where((entry) => entry.requestId != item.requestId)
          .toList();
      _actionMessage = 'Reschedule request ${status.toLowerCase()}.';
    });

    try {
      if (status == 'Approved') {
        await widget.bookingApi.approveRescheduleRequest(
          accessToken: widget.accessToken,
          requestId: item.requestId,
        );
      } else {
        await widget.bookingApi.rejectRescheduleRequest(
          accessToken: widget.accessToken,
          requestId: item.requestId,
          rejectionReason: reason!,
        );
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Reschedule request ${status.toLowerCase()}.'),
          duration: const Duration(milliseconds: 1500),
        ),
      );
      unawaited(_load());
    } catch (error) {
      if (!mounted) return;
      final message = errorMessageOf(error);
      setState(() {
        _rescheduleRequests = previous;
        _actionMessage = message;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );
    }
  }

  String _time(String raw) {
    final parts = raw.split(':');
    if (parts.length < 2) return raw;
    final hour = int.tryParse(parts[0]);
    if (hour == null) return raw;
    final suffix = hour >= 12 ? 'PM' : 'AM';
    final shown = hour % 12 == 0 ? 12 : hour % 12;
    return '$shown:${parts[1]} $suffix';
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings(context.watch<AppSettingsCubit>().state.language);
    final colors = context.colors;
    final text = Theme.of(context).textTheme;
    final profile = _profile;
    final pending = _requests
        .where((item) => item.status == 'Pending')
        .toList();
    final today = _todaySchedule;
    final cancelled = _cancelledAppointments;
    final checkedIn = today.where((item) => item.status == 'Checked-In').length;

    if (_loading && profile == null) {
      return const DoctorDashboardSkeleton();
    }
    if (_failed && profile == null) {
      // ScrollCenter: a plain Center overflows in short (landscape)
      // viewports because the error card is taller than the body.
      return ScrollCenter(
        child: StitchErrorState(
          title: s.pick(
            en: 'Could not load your dashboard',
            am: 'ዳሽቦርዱን መጫን አልተቻለም',
            om: 'Daashboordii fe\'uun hin danda\'amne',
            ti: 'ዳሽቦርድ ምጽዓን ኣይተኻእለን',
          ),
          message: s.t('Check your connection and try again.'),
          icon: Icons.wifi_off_rounded,
          retryLabel: s.t('Retry connection'),
          onRetry: _load,
        ),
      );
    }

    final cards = [
      _MetricCard(
        label: s.t('Pending Requests'),
        value: '${pending.length}',
        icon: Icons.pending_actions_outlined,
        tone: colors.warning,
      ),
      _MetricCard(
        label: s.pick(
          en: "Today's Visits",
          am: 'የዛሬ ጉብኝቶች',
          om: 'Daawwannaa har\'aa',
          ti: 'ናይ ሎሚ ምብጻሓት',
        ),
        value: '${today.length}',
        icon: Icons.calendar_month_outlined,
        tone: colors.brand,
      ),
      _MetricCard(
        label: s.t('Checked-In'),
        value: '$checkedIn',
        icon: Icons.how_to_reg_outlined,
        tone: colors.secondary,
      ),
      _MetricCard(
        label: s.t('Reschedule Requests'),
        value: '${_rescheduleRequests.length}',
        icon: Icons.schedule_outlined,
        tone: colors.brand,
      ),
    ];

    return RefreshIndicator(
      onRefresh: _load,
      child: MediConnectTealPage(
        header: MediConnectTealHeader(
          greeting: (profile?.qualification?.trim().isNotEmpty ?? false)
              ? profile!.qualification!
              : s.pick(
                  en: 'MediConnect clinician',
                  am: 'የMediConnect ሐኪም',
                  om: 'Ogeessa yaalaa MediConnect',
                  ti: 'ክኢላ ጥዕና MediConnect',
                ),
          title: profile?.fullName ?? s.t('Doctor'),
          onOpenNotifications: widget.onOpenNotifications,
          hasUnreadNotifications: widget.hasUnreadNotifications,
          actions: [
            StitchIconButton(
              icon: Icons.refresh_rounded,
              tooltip: s.t('Refresh'),
              onPressed: _load,
              onTeal: true,
              visualSize: 40,
              iconSize: 20,
            ),
          ],
        ),
        body: Padding(
          padding: const EdgeInsets.fromLTRB(
            Space.s16,
            Space.s20,
            Space.s16,
            Space.s24,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
          LayoutBuilder(
            builder: (context, box) {
              if (box.maxWidth >= 760) {
                return IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var i = 0; i < cards.length; i++) ...[
                        Expanded(child: cards[i]),
                        if (i != cards.length - 1)
                          const SizedBox(width: Space.s8),
                      ],
                    ],
                  ),
                );
              }
              if (box.maxWidth >= 280) {
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(child: cards[0]),
                          const SizedBox(width: Space.s8),
                          Expanded(child: cards[1]),
                        ],
                      ),
                    ),
                    const SizedBox(height: Space.s8),
                    IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(child: cards[2]),
                          const SizedBox(width: Space.s8),
                          Expanded(child: cards[3]),
                        ],
                      ),
                    ),
                  ],
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var i = 0; i < cards.length; i++) ...[
                    cards[i],
                    if (i != cards.length - 1) const SizedBox(height: Space.s8),
                  ],
                ],
              );
            },
          ),
          const SizedBox(height: Space.s24),
          _SectionHeading(
            title: s.t('Pending Requests'),
            actionLabel: '${s.t('Review all')} (${pending.length})',
            onAction: widget.onOpenRequests,
          ),
          const SizedBox(height: Space.s12),
          if (_actionMessage != null) ...[
            Padding(
              padding: const EdgeInsets.only(bottom: Space.s8),
              child: Text(
                _actionMessage!,
                style: text.bodySmall?.copyWith(color: colors.text2),
              ),
            ),
          ],
          if (_loading)
            const LinearProgressIndicator()
          else if (pending.isEmpty)
            StitchEmptyState(
              icon: Icons.inbox_outlined,
              title: s.pick(
                en: "You're all caught up",
                am: 'ሁሉም ተጠናቋል',
                om: 'Hundi xumurameera',
                ti: 'ኩሉ ተዛዚሙ',
              ),
              subtitle: s.pick(
                en: 'New appointment requests will appear here.',
                am: 'አዲስ የቀጠሮ ጥያቄዎች እዚህ ይታያሉ።',
                om: 'Gaaffileen beellamaa haaraan asitti mul\'atu.',
                ti: 'ሓደሽቲ ሕቶታት ቆጸራ ኣብዚ ክረኣዩ እዮም።',
              ),
            )
          else
            _RequestCard(
              item: pending.first,
              onApprove: () => _setRequestStatus(pending.first, 'Confirmed'),
              onReject: () => _setRequestStatus(pending.first, 'Rejected'),
            ),
          const SizedBox(height: Space.s24),
          _SectionHeading(
            title: s.t("Today's Schedule"),
            actionLabel: s.pick(
              en: 'Full schedule',
              am: 'ሙሉ መርሐ ግብር',
              om: 'Sagantaa guutuu',
              ti: 'ምሉእ መደብ',
            ),
            onAction: widget.onOpenSchedule,
          ),
          const SizedBox(height: Space.s12),
          if (_loading)
            const LinearProgressIndicator()
          else if (today.isEmpty)
            StitchEmptyState(
              icon: Icons.event_available_outlined,
              title: s.pick(
                en: 'No visits scheduled today',
                am: 'ዛሬ የተያዘ ቀጠሮ የለም',
                om: 'Har\'a daawwannaan qabame hin jiru',
                ti: 'ሎሚ ዝተመደበ ምብጻሕ የለን',
              ),
              subtitle: s.pick(
                en: 'Your confirmed appointments will appear here.',
                am: 'የተረጋገጡ ቀጠሮዎችዎ እዚህ ይታያሉ።',
                om: 'Beellamoonni keessan mirkanaa\'an asitti mul\'atu.',
                ti: 'ዝተረጋገጹ ቆጸራታትኩም ኣብዚ ክረኣዩ እዮም።',
              ),
            )
          else
            StitchCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  for (var i = 0; i < today.length; i++) ...[
                    _ScheduleRow(
                      item: today[i],
                      time: _time(today[i].startTime),
                    ),
                    if (i != today.length - 1) const Divider(height: 1),
                  ],
                ],
              ),
            ),
          const SizedBox(height: Space.s24),
          _SectionHeading(
            title: s.t('Reschedule Requests'),
            actionLabel: '${s.t('Review all')} (${_rescheduleRequests.length})',
            onAction: widget.onOpenRescheduleRequests,
          ),
          const SizedBox(height: Space.s12),
          if (_loading)
            const LinearProgressIndicator()
          else if (_rescheduleRequests.isEmpty)
            StitchEmptyState(
              icon: Icons.schedule_outlined,
              title: s.pick(
                en: 'No pending reschedule requests',
                am: 'የሚጠበቅ የቀጠሮ መቀየር ጥያቄ የለም',
                om: 'Gaaffiin yeroo jijjiiruu eegu hin jiru',
                ti: 'ዝጽበ ሕቶ ምቕያር ቆጸራ የለን',
              ),
              subtitle: s.pick(
                en: "Patients' reschedule requests will appear here.",
                am: 'የታካሚዎች የቀጠሮ መቀየር ጥያቄዎች እዚህ ይታያሉ።',
                om: 'Gaaffileen yeroo jijjiiruu dhukkubsattootaa asitti mul\'atu.',
                ti: 'ሕቶታት ምቕያር ቆጸራ ሕሙማት ኣብዚ ክረኣዩ እዮም።',
              ),
            )
          else
            ..._rescheduleRequests.map(
              (item) => _RescheduleRequestCard(
                item: item,
                onApprove: () => _setRescheduleRequestStatus(item, 'Approved'),
                onReject: () => _setRescheduleRequestStatus(item, 'Rejected'),
              ),
            ),
          const SizedBox(height: Space.s24),
          _SectionHeading(
            title: '${s.t('Cancelled Appointments')} (${cancelled.length})',
          ),
          const SizedBox(height: Space.s12),
          if (_loading)
            const LinearProgressIndicator()
          else if (cancelled.isEmpty)
            StitchEmptyState(
              icon: Icons.cancel_outlined,
              title: s.pick(
                en: 'No cancelled appointments',
                am: 'የተሰረዙ ቀጠሮዎች የሉም',
                om: 'Beellamoonni haqaman hin jiran',
                ti: 'ዝተሰረዙ ቆጸራታት የለዉን',
              ),
              subtitle: s.pick(
                en: 'Patient cancellations will appear here.',
                am: 'የታካሚ ስረዛዎች እዚህ ይታያሉ።',
                om: 'Haqamni dhukkubsattootaa asitti mul\'ata.',
                ti: 'ስረዛታት ሕሙማት ኣብዚ ክረኣዩ እዮም።',
              ),
            )
          else
            StitchCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  for (var i = 0; i < cancelled.length; i++) ...[
                    _ScheduleRow(
                      item: cancelled[i],
                      time: _time(cancelled[i].startTime),
                      subtitle:
                          '${cancelled[i].appointmentDate} · '
                          '${cancelled[i].visitType == 'FOLLOW_UP' ? 'Follow-Up' : 'Initial Visit'}',
                    ),
                    if (i != cancelled.length - 1) const Divider(height: 1),
                  ],
                ],
              ),
            ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.tone,
  });
  final String label;
  final String value;
  final IconData icon;
  final Color tone;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final text = Theme.of(context).textTheme;
    return StitchCard(
      padding: const EdgeInsets.all(Space.s12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: tone, size: 20),
          const SizedBox(height: Space.s8),
          Text(
            value,
            style: text.headlineSmall?.copyWith(fontWeight: FontWeight.w500),
          ),
          Text(
            label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: text.labelSmall?.copyWith(color: colors.text2),
          ),
        ],
      ),
    );
  }
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({
    required this.title,
    this.actionLabel,
    this.onAction,
  });
  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Row(
      children: [
        Expanded(child: Text(title, style: text.titleLarge)),
        if (actionLabel != null && onAction != null)
          TextButton(onPressed: onAction, child: Text(actionLabel!)),
      ],
    );
  }
}

class _RequestCard extends StatelessWidget {
  const _RequestCard({
    required this.item,
    required this.onApprove,
    required this.onReject,
  });
  final AppointmentItem item;
  final VoidCallback onApprove;
  final VoidCallback onReject;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final text = Theme.of(context).textTheme;
    return StitchCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              StitchAvatar(
                name: item.patientName ?? item.referenceCode,
                size: 42,
              ),
              const SizedBox(width: Space.s12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.patientName ?? 'Patient',
                      style: text.titleMedium,
                    ),
                    Text(
                      '${item.visitType == 'FOLLOW_UP' ? 'Follow-Up' : 'Initial Visit'} · Today, ${_formatTime(item.startTime)}',
                      style: text.bodySmall?.copyWith(color: colors.text2),
                    ),
                  ],
                ),
              ),
              const StitchStatusBadge(
                label: 'Pending',
                tone: StitchBadgeTone.warning,
              ),
            ],
          ),
          if (item.reasonForVisit?.isNotEmpty == true) ...[
            const SizedBox(height: Space.s12),
            Text(
              'Clinical reason: ${item.reasonForVisit}',
              style: text.bodyMedium?.copyWith(color: colors.text2),
            ),
          ],
          const SizedBox(height: Space.s16),
          Row(
            children: [
              Expanded(
                child: FilledButton(
                  onPressed: onApprove,
                  child: const Text('Approve'),
                ),
              ),
              const SizedBox(width: Space.s8),
              Expanded(
                child: OutlinedButton(
                  onPressed: onReject,
                  child: const Text('Reject'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ScheduleRow extends StatelessWidget {
  const _ScheduleRow({
    required this.item,
    required this.time,
    this.subtitle,
  });
  final AppointmentItem item;
  final String time;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.all(Space.s16),
      child: Row(
        children: [
          SizedBox(width: 76, child: Text(time, style: text.labelLarge)),
          const SizedBox(width: Space.s8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.patientName ?? 'Patient', style: text.titleMedium),
                Text(
                  subtitle ??
                      (item.visitType == 'FOLLOW_UP'
                          ? 'Follow-Up'
                          : 'Initial Visit'),
                  style: text.bodySmall?.copyWith(color: colors.text2),
                ),
              ],
            ),
          ),
          StitchStatusBadge.forStatus(item.status),
        ],
      ),
    );
  }
}

class _RescheduleRequestCard extends StatelessWidget {
  const _RescheduleRequestCard({
    required this.item,
    required this.onApprove,
    required this.onReject,
  });
  final RescheduleRequestItem item;
  final VoidCallback onApprove;
  final VoidCallback onReject;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final text = Theme.of(context).textTheme;
    return StitchCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              StitchAvatar(name: item.patientName ?? 'Patient', size: 42),
              const SizedBox(width: Space.s12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.patientName ?? 'Patient',
                      style: text.titleMedium,
                    ),
                    Text(
                      '${_formatDate(item.newSlotStartUtc)} · '
                      '${_formatTimeOfDay(item.newSlotStartUtc)}–'
                      '${_formatTimeOfDay(item.newSlotEndUtc)}',
                      style: text.bodySmall?.copyWith(color: colors.text2),
                    ),
                    const SizedBox(height: Space.s4),
                    Text(
                      'Reference: ${item.referenceCode}',
                      style: text.labelSmall?.copyWith(color: colors.text2),
                    ),
                  ],
                ),
              ),
              const StitchStatusBadge(
                label: 'Pending',
                tone: StitchBadgeTone.warning,
              ),
            ],
          ),
          const SizedBox(height: Space.s16),
          Row(
            children: [
              Expanded(
                child: FilledButton(
                  onPressed: onApprove,
                  child: const Text('Approve'),
                ),
              ),
              const SizedBox(width: Space.s8),
              Expanded(
                child: OutlinedButton(
                  onPressed: onReject,
                  child: const Text('Reject'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

String _formatDate(DateTime utc) {
  final eat = toEatTime(utc);
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  return '${months[eat.month - 1]} ${eat.day}, ${eat.year}';
}

String _formatTimeOfDay(DateTime utc) {
  final eat = toEatTime(utc);
  final hour = eat.hour;
  final suffix = hour >= 12 ? 'PM' : 'AM';
  final shown = hour % 12 == 0 ? 12 : hour % 12;
  return '$shown:${eat.minute.toString().padLeft(2, '0')} $suffix';
}

String _formatTime(String raw) {
  final parts = raw.split(':');
  if (parts.length < 2) return raw;
  final hour = int.tryParse(parts[0]);
  if (hour == null) return raw;
  return '${hour % 12 == 0 ? 12 : hour % 12}:${parts[1]} ${hour >= 12 ? 'PM' : 'AM'}';
}
