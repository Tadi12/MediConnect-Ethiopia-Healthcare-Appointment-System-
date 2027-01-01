import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/utils/ethiopian_calendar.dart';
import '../../../design/stitch_widgets.dart';
import '../../../design/tokens.dart';
import '../data/appointment_actions_api_client.dart';
import '../data/booking_api_client.dart';
import '../domain/booking_models.dart';
import '../../../core/utils/error_message.dart';
import 'consultation_completion_screen.dart';

enum _QueueFilter { checkedIn, inConsultation, confirmed, completed, cancelled }

class DoctorAppointmentQueueScreen extends StatefulWidget {
  const DoctorAppointmentQueueScreen({
    super.key,
    required this.accessToken,
    required this.api,
    this.consultationApi,
    this.onJoinVideoCall,
    this.onOpenNotifications,
    this.hasUnreadNotifications = false,
  });

  final String accessToken;
  final BookingGateway api;
  final DoctorConsultationGateway? consultationApi;
  final void Function(AppointmentItem appointment)? onJoinVideoCall;
  final VoidCallback? onOpenNotifications;
  final bool hasUnreadNotifications;

  @override
  State<DoctorAppointmentQueueScreen> createState() =>
      _DoctorAppointmentQueueScreenState();
}

class _DoctorAppointmentQueueScreenState
    extends State<DoctorAppointmentQueueScreen> {
  List<AppointmentItem> _appointments = const [];
  bool _loading = true;
  bool _failed = false;
  _QueueFilter _filter = _QueueFilter.checkedIn;

  @override
  void initState() {
    super.initState();
    _load();
  }

  String get _today {
    final now = toEatTime(DateTime.now().toUtc());
    return '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
  }

  List<AppointmentItem> get _todayAppointments =>
      _appointments.where((item) => item.appointmentDate == _today).toList()
        ..sort((a, b) => a.startTime.compareTo(b.startTime));

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final items = widget.consultationApi != null
          ? await widget.consultationApi!.getDoctorAppointments(
              accessToken: widget.accessToken,
            )
          : await widget.api.getDoctorQueue(accessToken: widget.accessToken);
      if (!mounted) return;
      setState(() {
        _appointments = items;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failed = true;
      });
    }
  }

  List<AppointmentItem> _itemsFor(_QueueFilter filter) {
    final statuses = switch (filter) {
      _QueueFilter.checkedIn => const {'Checked-In'},
      _QueueFilter.inConsultation => const {'In-Consultation'},
      _QueueFilter.confirmed => const {'Approved', 'Confirmed'},
      _QueueFilter.completed => const {'Completed'},
      _QueueFilter.cancelled => const {
        'Cancelled',
        'Rejected',
        'Expired',
        'Missed',
      },
    };
    return _todayAppointments
        .where((appointment) => statuses.contains(appointment.status))
        .toList();
  }

  int _count(_QueueFilter filter) => _itemsFor(filter).length;

  String _todayLabel() {
    final now = toEatTime(DateTime.now().toUtc());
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
    return 'Today, ${months[now.month - 1]} ${now.day}';
  }

  String _formatTime(String raw, [String languageCode = 'en']) =>
      formatEthiopianTime(raw, languageCode: languageCode);

  Future<void> _openDetails(AppointmentItem appointment) async {
    await showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (sheetContext) {
        final colors = sheetContext.colors;
        final text = Theme.of(sheetContext).textTheme;
        return Padding(
          padding: const EdgeInsets.fromLTRB(
            Space.s20,
            Space.s20,
            Space.s20,
            Space.s24,
          ),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        appointment.patientName ?? 'Patient details',
                        style: text.headlineSmall,
                      ),
                    ),
                    StitchStatusBadge.forStatus(appointment.status),
                  ],
                ),
                const SizedBox(height: Space.s16),
                _DetailLine(
                  label: appStringsOf(sheetContext).t('Reference ID'),
                  value: appointment.referenceCode,
                ),
                _DetailLine(
                  label: appStringsOf(sheetContext).t('Visit type'),
                  value: appointment.visitType == 'FOLLOW_UP'
                      ? 'Follow-Up'
                      : 'Initial Visit',
                ),
                _DetailLine(
                  label: appStringsOf(sheetContext).t('Time slot'),
                  value:
                      formatEthiopianTimeRange(
                        appointment.startTime,
                        appointment.endTime,
                        languageCode: appStringsOf(sheetContext).lang.name,
                      ),
                ),
                if (appointment.facilityName?.isNotEmpty == true)
                  _DetailLine(
                    label: appStringsOf(sheetContext).t('Facility'),
                    value: appointment.facilityName!,
                  ),
                if (appointment.reasonForVisit?.isNotEmpty == true) ...[
                  const SizedBox(height: Space.s12),
                  Text(
                    'Clinical reason',
                    style: text.labelLarge?.copyWith(color: colors.text2),
                  ),
                  const SizedBox(height: Space.s4),
                  Text(appointment.reasonForVisit!, style: text.bodyLarge),
                ],
                const SizedBox(height: Space.s20),
                if (appointment.canJoinVideoCall &&
                    widget.onJoinVideoCall != null) ...[
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: () {
                        Navigator.pop(sheetContext);
                        widget.onJoinVideoCall!(appointment);
                      },
                      icon: const Icon(Icons.videocam_rounded),
                      label: const Text('Join video call'),
                    ),
                  ),
                  const SizedBox(height: Space.s12),
                ],
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () => Navigator.pop(sheetContext),
                    child: const Text('Close details'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _startConsultation(AppointmentItem appointment) async {
    var current = appointment;
    if (current.status == 'Checked-In' && widget.consultationApi != null) {
      try {
        current = await widget.consultationApi!.startDoctorConsultation(
          accessToken: widget.accessToken,
          appointmentId: current.appointmentId,
        );
        if (mounted) await _load();
      } catch (error) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(errorMessageOf(error))),
        );
        return;
      }
    }
    if (!mounted) return;
    final completed = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => ConsultationCompletionScreen(
          accessToken: widget.accessToken,
          api: widget.api,
          consultationApi: widget.consultationApi,
          appointment: current,
        ),
      ),
    );
    if (completed == true && mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings(context.watch<AppSettingsCubit>().state.language);
    final today = _todayAppointments;
    final visible = _itemsFor(_filter);
    String? facility;
    for (final appointment in today) {
      final name = appointment.facilityName;
      if (name != null && name.isNotEmpty) {
        facility = name;
        break;
      }
    }

    return RefreshIndicator(
      onRefresh: _load,
      child: MediConnectTealPage(
        header: MediConnectTealHeader(
          title: s.t('Appointment Queue'),
          subtitle: '${_todayLabel()}${facility == null ? '' : ' · $facility'} (${today.length})',
          onOpenNotifications: widget.onOpenNotifications,
          hasUnreadNotifications: widget.hasUnreadNotifications,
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
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _QueueFilterChip(
                  label: s.t('Checked-In'),
                  count: _count(_QueueFilter.checkedIn),
                  selected: _filter == _QueueFilter.checkedIn,
                  onTap: () => setState(() => _filter = _QueueFilter.checkedIn),
                ),
                const SizedBox(width: Space.s8),
                _QueueFilterChip(
                  label: s.pick(
                    en: 'In Consultation',
                    am: 'በምክክር ላይ',
                    om: 'Gorsa keessa',
                    ti: 'ኣብ ምምካር',
                  ),
                  count: _count(_QueueFilter.inConsultation),
                  selected: _filter == _QueueFilter.inConsultation,
                  onTap: () =>
                      setState(() => _filter = _QueueFilter.inConsultation),
                ),
                const SizedBox(width: Space.s8),
                _QueueFilterChip(
                  label: s.t('Confirmed'),
                  count: _count(_QueueFilter.confirmed),
                  selected: _filter == _QueueFilter.confirmed,
                  onTap: () => setState(() => _filter = _QueueFilter.confirmed),
                ),
                const SizedBox(width: Space.s8),
                _QueueFilterChip(
                  label: s.t('Completed'),
                  count: _count(_QueueFilter.completed),
                  selected: _filter == _QueueFilter.completed,
                  onTap: () => setState(() => _filter = _QueueFilter.completed),
                ),
                const SizedBox(width: Space.s8),
                _QueueFilterChip(
                  label: s.t('Cancelled'),
                  count: _count(_QueueFilter.cancelled),
                  selected: _filter == _QueueFilter.cancelled,
                  onTap: () => setState(() => _filter = _QueueFilter.cancelled),
                ),
                const SizedBox(width: Space.s8),
                StitchIconButton(
                  tooltip: s.t('Refresh queue'),
                  icon: Icons.refresh_rounded,
                  onPressed: _loading ? null : _load,
                ),
              ],
            ),
          ),
          const SizedBox(height: Space.s16),
          if (_loading)
            const Column(
              children: [
                StitchSkeletonCard(),
                SizedBox(height: Space.s12),
                StitchSkeletonCard(),
              ],
            )
          else if (_failed)
            StitchEmptyState(
              icon: Icons.cloud_off_outlined,
              title: s.pick(
                en: 'Could not load the queue',
                am: 'ወረፋውን መጫን አልተቻለም',
                om: 'Tartiiba fe\'uun hin danda\'amne',
                ti: 'ሪጋ ምጽዓን ኣይተኻእለን',
              ),
              subtitle: s.t('Check your connection and try again.'),
              actionLabel: s.t('Try again'),
              onAction: _load,
            )
          else if (visible.isEmpty)
            StitchEmptyState(
              icon: Icons.event_available_outlined,
              title: s.pick(
                en: 'No ${_filter.label.toLowerCase()} appointments',
                am: 'ምንም ቀጠሮ የለም',
                om: 'Beellamni hin jiru',
                ti: 'ዝኾነ ቆጸራ የለን',
              ),
              subtitle: s.pick(
                en: 'Appointments in this part of today’s queue will appear here.',
                am: 'በዚህ የዛሬ ወረፋ ክፍል ውስጥ ያሉ ቀጠሮዎች እዚህ ይታያሉ።',
                om: 'Beellamoonni kutaa tartiiba har\'aa kana keessa jiran asitti mul\'atu.',
                ti: 'ኣብዚ ክፋል ናይ ሎሚ ሪጋ ዘለዉ ቆጸራታት ኣብዚ ክረኣዩ እዮም።',
              ),
            )
          else
            ...visible.map(
              (appointment) => Padding(
                padding: const EdgeInsets.only(bottom: Space.s12),
                child: _QueueAppointmentCard(
                  appointment: appointment,
                  time: _formatTime(appointment.startTime, s.lang.name),
                  onStart: () => _startConsultation(appointment),
                  onOpenDetails: () => _openDetails(appointment),
                  onJoinVideoCall:
                      appointment.canJoinVideoCall &&
                          widget.onJoinVideoCall != null
                      ? () => widget.onJoinVideoCall!(appointment)
                      : null,
                ),
              ),
            ),
            ],
          ),
        ),
      ),
    );
  }
}

extension on _QueueFilter {
  String get label => switch (this) {
    _QueueFilter.checkedIn => 'Checked-In',
    _QueueFilter.inConsultation => 'In-Consultation',
    _QueueFilter.confirmed => 'Confirmed',
    _QueueFilter.completed => 'Completed',
    _QueueFilter.cancelled => 'Cancelled',
  };
}

class _QueueFilterChip extends StatelessWidget {
  const _QueueFilterChip({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return ChoiceChip(
      selected: selected,
      onSelected: (_) => onTap(),
      label: Text('$label ($count)'),
      selectedColor: colors.primaryContainer,
      labelStyle: Theme.of(context).textTheme.labelLarge?.copyWith(
        color: selected ? colors.onPrimaryContainer : colors.text2,
        fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
      ),
      side: BorderSide(color: selected ? colors.brand : colors.borderSubtle),
      showCheckmark: false,
    );
  }
}

class _QueueAppointmentCard extends StatelessWidget {
  const _QueueAppointmentCard({
    required this.appointment,
    required this.time,
    required this.onStart,
    required this.onOpenDetails,
    this.onJoinVideoCall,
  });
  final AppointmentItem appointment;
  final String time;
  final VoidCallback onStart;
  final VoidCallback onOpenDetails;
  final VoidCallback? onJoinVideoCall;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final text = Theme.of(context).textTheme;
    final checkedIn = appointment.status == 'Checked-In';
    final inConsultation = appointment.status == 'In-Consultation';
    final canConsult = checkedIn || inConsultation;
    final visit = appointment.visitType == 'FOLLOW_UP'
        ? 'Follow-Up'
        : 'Initial Visit';
    return StitchCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              StitchAvatar(
                name: appointment.patientName ?? 'Patient',
                size: 46,
              ),
              const SizedBox(width: Space.s12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      appointment.patientName ?? 'Patient',
                      style: text.titleMedium,
                    ),
                    const SizedBox(height: Space.s2),
                    Text(
                      visit,
                      style: text.bodySmall?.copyWith(color: colors.text2),
                    ),
                  ],
                ),
              ),
              StitchStatusBadge.forStatus(appointment.status),
            ],
          ),
          const SizedBox(height: Space.s16),
          Text(
            'Time Slot',
            style: text.labelMedium?.copyWith(color: colors.text2),
          ),
          const SizedBox(height: Space.s4),
          Row(
            children: [
              Icon(Icons.schedule_outlined, size: 18, color: colors.brand),
              const SizedBox(width: Space.s8),
              Expanded(
                child: Text(
                  time,
                  style: text.bodyLarge?.copyWith(
                    fontFeatures: AppType.tabular,
                  ),
                ),
              ),
              const SizedBox(width: Space.s8),
              if (checkedIn)
                Text(
                  'Checked in',
                  style: text.labelMedium?.copyWith(color: colors.secondary),
                )
              else if (inConsultation)
                Text(
                  'In consultation',
                  style: text.labelMedium?.copyWith(color: colors.brand),
                ),
            ],
          ),
          const SizedBox(height: Space.s8),
          Row(
            children: [
              Icon(
                Icons.confirmation_number_outlined,
                size: 18,
                color: colors.text3,
              ),
              const SizedBox(width: Space.s8),
              Text(
                'Reference ID ',
                style: text.bodySmall?.copyWith(color: colors.text2),
              ),
              Flexible(child: StitchMonoBadge(text: appointment.referenceCode)),
            ],
          ),
          if (appointment.reasonForVisit?.isNotEmpty == true) ...[
            const SizedBox(height: Space.s12),
            Text(
              'Clinical reason',
              style: text.labelMedium?.copyWith(color: colors.text2),
            ),
            const SizedBox(height: Space.s4),
            Text(
              appointment.reasonForVisit!,
              style: text.bodyMedium,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
            ),
          ],
          const SizedBox(height: Space.s16),
          if (onJoinVideoCall != null) ...[
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: onJoinVideoCall,
                icon: const Icon(Icons.videocam_rounded),
                label: const Text('Join video call'),
              ),
            ),
            const SizedBox(height: Space.s8),
          ],
          if (canConsult)
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: onStart,
                icon: Icon(
                  inConsultation
                      ? Icons.check_circle_outline
                      : Icons.play_arrow_rounded,
                ),
                label: Text(
                  inConsultation ? 'Complete Consultation' : 'Start Consultation',
                ),
              ),
            )
          else
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: onOpenDetails,
                icon: const Icon(Icons.open_in_new_rounded),
                label: const Text('Open Details'),
              ),
            ),
        ],
      ),
    );
  }
}

class _DetailLine extends StatelessWidget {
  const _DetailLine({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.s12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 96,
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(color: colors.text2),
            ),
          ),
          Expanded(
            child: Text(value, style: Theme.of(context).textTheme.bodyMedium),
          ),
        ],
      ),
    );
  }
}
