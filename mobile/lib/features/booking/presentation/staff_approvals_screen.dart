import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/utils/ethiopian_calendar.dart';
import '../../../design/stitch_widgets.dart';
import '../../../design/tokens.dart';
import '../../auth/presentation/widgets/auth_feedback_banner.dart';
import '../../booking/data/appointment_actions_api_client.dart';
import '../../booking/data/booking_api_client.dart';
import '../../booking/domain/booking_models.dart';
import '../../../core/utils/error_message.dart';

enum _RequestFilter { pending, approved, rejected, cancelled }

class StaffApprovalsScreen extends StatefulWidget {
  const StaffApprovalsScreen({
    super.key,
    required this.accessToken,
    required this.api,
    this.receptionApi,
    this.initialItems,
    this.onOpenNotifications,
    this.hasUnreadNotifications = false,
  });

  final String accessToken;
  final BookingGateway api;
  final ReceptionGateway? receptionApi;
  final List<AppointmentItem>? initialItems;
  final VoidCallback? onOpenNotifications;
  final bool hasUnreadNotifications;

  @override
  State<StaffApprovalsScreen> createState() => _StaffApprovalsScreenState();
}

class _StaffApprovalsScreenState extends State<StaffApprovalsScreen> {
  List<AppointmentItem> _items = [];
  bool _loading = true;
  final Set<String> _updatingIds = <String>{};
  String? _feedback;
  bool _feedbackSuccess = false;
  _RequestFilter _filter = _RequestFilter.pending;

  @override
  void initState() {
    super.initState();
    if (widget.initialItems != null) {
      _items = widget.initialItems!;
      _loading = false;
    } else {
      _load();
    }
  }

  Future<void> _load({
    bool clearFeedback = true,
    bool showLoading = true,
  }) async {
    if (showLoading) {
      setState(() {
        _loading = true;
        if (clearFeedback) _feedback = null;
      });
    } else if (clearFeedback) {
      setState(() => _feedback = null);
    }
    try {
      final list = widget.receptionApi != null
          ? await widget.receptionApi!.listReceptionAppointments(
              accessToken: widget.accessToken,
            )
          : await widget.api.getDoctorQueue(accessToken: widget.accessToken);
      if (!mounted) return;
      setState(() {
        _items = list;
        _loading = false;
        _updatingIds.clear();
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _updatingIds.clear();
        _feedback = 'Could not load appointment requests. Try again.';
        _feedbackSuccess = false;
      });
    }
  }

  List<AppointmentItem> get _visibleItems => switch (_filter) {
    _RequestFilter.pending =>
      _items.where((item) => item.status == 'Pending').toList(),
    _RequestFilter.approved => _items
        .where((item) => item.status == 'Approved' || item.status == 'Confirmed')
        .toList(),
    _RequestFilter.rejected =>
      _items.where((item) => item.status == 'Rejected').toList(),
    _RequestFilter.cancelled =>
      _items.where((item) => item.status == 'Cancelled').toList(),
  };

  int _count(_RequestFilter filter) => _visibleItemsForCount(filter).length;

  List<AppointmentItem> _visibleItemsForCount(_RequestFilter filter) =>
      switch (filter) {
        _RequestFilter.pending =>
          _items.where((item) => item.status == 'Pending').toList(),
        _RequestFilter.approved => _items
            .where(
              (item) => item.status == 'Approved' || item.status == 'Confirmed',
            )
            .toList(),
        _RequestFilter.rejected =>
          _items.where((item) => item.status == 'Rejected').toList(),
        _RequestFilter.cancelled =>
          _items.where((item) => item.status == 'Cancelled').toList(),
      };

  Future<void> _updateStatus(
    AppointmentItem appointment,
    String status, {
    String? rejectionReason,
  }) async {
    final appointmentId = appointment.appointmentId;
    setState(() => _updatingIds.add(appointmentId));
    try {
      if (status == 'Confirmed') {
        if (widget.receptionApi != null) {
          await widget.receptionApi!.approveReceptionAppointment(
            accessToken: widget.accessToken,
            appointmentId: appointment.appointmentId,
          );
        } else {
          await widget.api.updateStatus(
            accessToken: widget.accessToken,
            appointmentId: appointment.appointmentId,
            status: status,
          );
        }
      } else if (status == 'Rejected') {
        if (widget.receptionApi != null) {
          await widget.receptionApi!.rejectReceptionAppointment(
            accessToken: widget.accessToken,
            appointmentId: appointment.appointmentId,
            rejectionReason: rejectionReason ?? '',
          );
        } else {
          await widget.api.updateStatus(
            accessToken: widget.accessToken,
            appointmentId: appointment.appointmentId,
            status: status,
            rejectionReason: rejectionReason,
          );
        }
      } else {
        await widget.api.updateStatus(
          accessToken: widget.accessToken,
          appointmentId: appointment.appointmentId,
          status: status,
          rejectionReason: rejectionReason,
        );
      }
      if (!mounted) return;
      setState(() {
        _feedback = status == 'Confirmed'
            ? 'Appointment approved. The patient’s QR ticket is ready.'
            : status == 'Rejected'
            ? 'Appointment request rejected.'
            : 'Appointment updated to $status.';
        _feedbackSuccess = true;
      });
      await _load(clearFeedback: false, showLoading: false);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _updatingIds.remove(appointmentId);
        _feedback = errorMessageOf(error);
        _feedbackSuccess = false;
      });
    }
  }

  Future<void> _openRejectSheet(AppointmentItem appointment) async {
    final controller = TextEditingController();
    final reason = await showModalBottomSheet<String>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (sheetContext) {
        final colors = sheetContext.colors;
        final text = Theme.of(sheetContext).textTheme;
        return Padding(
          padding: EdgeInsets.fromLTRB(
            Space.s16,
            Space.s16,
            Space.s16,
            Space.s16 +
                MediaQuery.viewPaddingOf(sheetContext).bottom +
                MediaQuery.viewInsetsOf(sheetContext).bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Reject this request?', style: text.titleLarge),
              const SizedBox(height: Space.s4),
              Text(
                '${appointment.patientName ?? appointment.referenceCode} · ${_dateLabel(appointment.appointmentDate)} ${_timeLabel(appointment.startTime, appStringsOf(sheetContext).lang.name)}',
                style: text.bodySmall?.copyWith(color: colors.text2),
              ),
              const SizedBox(height: Space.s16),
              TextField(
                controller: controller,
                autofocus: true,
                maxLines: 2,
                decoration: InputDecoration(
                  labelText: appStringsOf(sheetContext).t('Reason for rejection'),
                  hintText: 'Let the patient know why this request cannot be accepted',
                ),
              ),
              const SizedBox(height: Space.s16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(sheetContext),
                      child: const Text('Keep request'),
                    ),
                  ),
                  const SizedBox(width: Space.s12),
                  Expanded(
                    child: FilledButton(
                      onPressed: () {
                        final value = controller.text.trim();
                        if (value.isNotEmpty) {
                          Navigator.pop(sheetContext, value);
                        }
                      },
                      child: const Text('Reject'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
    controller.dispose();
    if (reason != null && reason.isNotEmpty && mounted) {
      await _updateStatus(appointment, 'Rejected', rejectionReason: reason);
    }
  }

  Future<void> _openCancelSheet(AppointmentItem appointment) async {
    final controller = TextEditingController();
    final reason = await showModalBottomSheet<String>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (sheetContext) {
        final colors = sheetContext.colors;
        final text = Theme.of(sheetContext).textTheme;
        return Padding(
          padding: EdgeInsets.fromLTRB(
            Space.s16,
            Space.s16,
            Space.s16,
            Space.s16 +
                MediaQuery.viewPaddingOf(sheetContext).bottom +
                MediaQuery.viewInsetsOf(sheetContext).bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Cancel this appointment?', style: text.titleLarge),
              const SizedBox(height: Space.s4),
              Text(
                '${appointment.patientName ?? appointment.referenceCode} · ${_dateLabel(appointment.appointmentDate)} ${_timeLabel(appointment.startTime, appStringsOf(sheetContext).lang.name)}',
                style: text.bodySmall?.copyWith(color: colors.text2),
              ),
              const SizedBox(height: Space.s16),
              TextField(
                controller: controller,
                autofocus: true,
                maxLines: 2,
                decoration: InputDecoration(
                  labelText: appStringsOf(sheetContext).t('Cancellation reason'),
                  hintText: 'Tell the patient why this appointment is cancelled',
                ),
              ),
              const SizedBox(height: Space.s16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(sheetContext),
                      child: const Text('Keep appointment'),
                    ),
                  ),
                  const SizedBox(width: Space.s12),
                  Expanded(
                    child: FilledButton(
                      onPressed: () {
                        final value = controller.text.trim();
                        if (value.length >= 3) {
                          Navigator.pop(sheetContext, value);
                        }
                      },
                      child: const Text('Cancel appointment'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
    controller.dispose();
    if (reason == null || reason.length < 3 || !mounted) return;
    final appointmentId = appointment.appointmentId;
    setState(() => _updatingIds.add(appointmentId));
    try {
      if (widget.receptionApi != null) {
        await widget.receptionApi!.cancelReceptionAppointment(
          accessToken: widget.accessToken,
          appointmentId: appointment.appointmentId,
          reason: reason,
        );
      }
      if (!mounted) return;
      setState(() {
        _feedback = 'Appointment cancelled. The patient was notified.';
        _feedbackSuccess = true;
      });
      await _load(clearFeedback: false, showLoading: false);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _updatingIds.remove(appointmentId);
        _feedback = errorMessageOf(error);
        _feedbackSuccess = false;
      });
    }
  }

  String _dateLabel(String raw) {
    final date = DateTime.tryParse(raw);
    if (date == null) return raw;
    final today = toEatTime(DateTime.now().toUtc());
    final localDate = DateTime(date.year, date.month, date.day);
    final todayDate = DateTime(today.year, today.month, today.day);
    final days = localDate.difference(todayDate).inDays;
    if (days == 0) return 'Today';
    if (days == 1) return 'Tomorrow';
    return '${date.day}/${date.month}/${date.year}';
  }

  String _timeLabel(String raw, [String languageCode = 'en']) =>
      formatEthiopianTime(raw, languageCode: languageCode);

  @override
  Widget build(BuildContext context) {
    final s = AppStrings(context.watch<AppSettingsCubit>().state.language);
    final visible = _visibleItems;

    return RefreshIndicator(
      onRefresh: _load,
      child: MediConnectTealPage(
        header: MediConnectTealHeader(
          title: s.t('Appointment Requests'),
          subtitle: s.pick(
            en: 'Approve to issue the patient’s QR ticket.',
            am: 'የታካሚውን QR ቲኬት ለመስጠት ያጽድቁ።',
            om: 'Tikkeetii QR dhukkubsataa kennuuf mirkaneessaa.',
            ti: 'ትኬት QR ሕሙም ንምሃብ ኣጽድቑ።',
          ),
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
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _RequestFilterChip(
                  label: s.t('Pending'),
                  count: _count(_RequestFilter.pending),
                  selected: _filter == _RequestFilter.pending,
                  onTap: () => setState(() => _filter = _RequestFilter.pending),
                ),
                const SizedBox(width: Space.s8),
                _RequestFilterChip(
                  label: s.t('Approved'),
                  count: _count(_RequestFilter.approved),
                  selected: _filter == _RequestFilter.approved,
                  onTap: () =>
                      setState(() => _filter = _RequestFilter.approved),
                ),
                const SizedBox(width: Space.s8),
                _RequestFilterChip(
                  label: s.t('Rejected'),
                  count: _count(_RequestFilter.rejected),
                  selected: _filter == _RequestFilter.rejected,
                  onTap: () =>
                      setState(() => _filter = _RequestFilter.rejected),
                ),
                const SizedBox(width: Space.s8),
                _RequestFilterChip(
                  label: s.t('Cancelled'),
                  count: _count(_RequestFilter.cancelled),
                  selected: _filter == _RequestFilter.cancelled,
                  onTap: () =>
                      setState(() => _filter = _RequestFilter.cancelled),
                ),
                const SizedBox(width: Space.s8),
                StitchIconButton(
                  tooltip: s.t('Refresh'),
                  icon: Icons.refresh_rounded,
                  onPressed: _loading ? null : _load,
                ),
              ],
            ),
          ),
          const SizedBox(height: Space.s16),
          if (_feedback != null) ...[
            AuthFeedbackBanner(
              message: _feedback!,
              isSuccess: _feedbackSuccess,
            ),
            const SizedBox(height: Space.s12),
          ],
          if (_loading)
            const Column(
              children: [
                StitchSkeletonCard(),
                SizedBox(height: Space.s12),
                StitchSkeletonCard(),
              ],
            )
          else if (visible.isEmpty)
            StitchEmptyState(
              icon: switch (_filter) {
                _RequestFilter.pending => Icons.inbox_outlined,
                _RequestFilter.approved => Icons.event_available_outlined,
                _RequestFilter.rejected => Icons.event_busy_outlined,
                _RequestFilter.cancelled => Icons.cancel_outlined,
              },
              title: switch (_filter) {
                _RequestFilter.pending => s.pick(
                  en: 'No pending requests',
                  am: 'በመጠባበቅ ላይ ያሉ ጥያቄዎች የሉም',
                  om: 'Gaaffiin eegu hin jiru',
                  ti: 'ዝጽበዩ ሕቶታት የለዉን',
                ),
                _RequestFilter.approved => s.pick(
                  en: 'No approved appointments',
                  am: 'የጸደቁ ቀጠሮዎች የሉም',
                  om: 'Beellamni mirkanaa\'e hin jiru',
                  ti: 'ዝጸደቑ ቆጸራታት የለዉን',
                ),
                _RequestFilter.rejected => s.pick(
                  en: 'No rejected requests',
                  am: 'ውድቅ የተደረጉ ጥያቄዎች የሉም',
                  om: 'Gaaffiin kufame hin jiru',
                  ti: 'ዝተነጽጉ ሕቶታት የለዉን',
                ),
                _RequestFilter.cancelled => s.pick(
                  en: 'No cancelled appointments',
                  am: 'የተሰረዙ ቀጠሮዎች የሉም',
                  om: 'Beellamoonni haqaman hin jiran',
                  ti: 'ዝተሰረዙ ቆጸራታት የለዉን',
                ),
              },
              subtitle: switch (_filter) {
                _RequestFilter.pending => s.pick(
                  en: 'New requests assigned to you will appear here.',
                  am: 'ለእርስዎ የተመደቡ አዲስ ጥያቄዎች እዚህ ይታያሉ።',
                  om: 'Gaaffileen haaraan isiniif ramadaman asitti mul\'atu.',
                  ti: 'ንዓኹም ዝተመደቡ ሓደሽቲ ሕቶታት ኣብዚ ክረኣዩ እዮም።',
                ),
                _RequestFilter.approved => s.pick(
                  en: 'Approved appointments will appear here.',
                  am: 'የጸደቁ ቀጠሮዎች እዚህ ይታያሉ።',
                  om: 'Beellamoonni mirkanaa\'an asitti mul\'atu.',
                  ti: 'ዝጸደቑ ቆጸራታት ኣብዚ ክረኣዩ እዮም።',
                ),
                _RequestFilter.rejected => s.pick(
                  en: 'Rejected requests will appear here.',
                  am: 'ውድቅ የተደረጉ ጥያቄዎች እዚህ ይታያሉ።',
                  om: 'Gaaffileen kufaman asitti mul\'atu.',
                  ti: 'ዝተነጽጉ ሕቶታት ኣብዚ ክረኣዩ እዮም።',
                ),
                _RequestFilter.cancelled => s.pick(
                  en: 'Cancelled appointments will appear here.',
                  am: 'የተሰረዙ ቀጠሮዎች እዚህ ይታያሉ።',
                  om: 'Beellamoonni haqaman asitti mul\'atu.',
                  ti: 'ዝተሰረዙ ቆጸራታት ኣብዚ ክረኣዩ እዮም።',
                ),
              },
            )
          else
            ...visible.map(
              (appointment) => Padding(
                padding: const EdgeInsets.only(bottom: Space.s12),
                child: _AppointmentRequestCard(
                  appointment: appointment,
                  updating: _updatingIds.contains(appointment.appointmentId),
                  onApprove: () => _updateStatus(appointment, 'Confirmed'),
                  onReject: () => _openRejectSheet(appointment),
                  onCancel: () => _openCancelSheet(appointment),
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

class _RequestFilterChip extends StatelessWidget {
  const _RequestFilterChip({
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
    return Semantics(
      button: true,
      selected: selected,
      label: '$label, $count appointments',
      child: ChoiceChip(
        selected: selected,
        onSelected: (_) => onTap(),
        label: Text('$label ($count)'),
        selectedColor: colors.primaryContainer,
        labelStyle: Theme.of(context).textTheme.labelLarge?.copyWith(
          color: selected ? colors.onPrimaryContainer : colors.text2,
          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
        ),
        side: BorderSide(color: selected ? colors.brand : colors.borderSubtle),
        showCheckmark: false,
      ),
    );
  }
}

class _AppointmentRequestCard extends StatelessWidget {
  const _AppointmentRequestCard({
    required this.appointment,
    required this.updating,
    required this.onApprove,
    required this.onReject,
    required this.onCancel,
  });

  final AppointmentItem appointment;
  final bool updating;
  final VoidCallback onApprove;
  final VoidCallback onReject;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final colors = context.colors;
    final date = _RequestCardFormat.date(appointment.appointmentDate);
    final time = _RequestCardFormat.time(appointment.startTime);
    final visit = appointment.visitType == 'FOLLOW_UP'
        ? 'Follow-Up'
        : 'Initial Visit';

    return StitchCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              StitchAvatar(
                name: appointment.patientName ?? appointment.referenceCode,
                size: 48,
              ),
              const SizedBox(width: Space.s12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FitText(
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
              // Loose-flexed: badge label scales down (never truncates) and
              // the row cannot overflow at large text scales.
              Flexible(child: StitchStatusBadge.forStatus(appointment.status)),
            ],
          ),
          const SizedBox(height: Space.s16),
          Text(
            'Requested Slot',
            style: text.labelMedium?.copyWith(color: colors.text2),
          ),
          const SizedBox(height: Space.s4),
          Row(
            children: [
              Icon(
                Icons.calendar_today_outlined,
                size: 18,
                color: colors.brand,
              ),
              const SizedBox(width: Space.s8),
              Expanded(child: Text('$date · $time', style: text.bodyLarge)),
            ],
          ),
          const SizedBox(height: Space.s8),
          Wrap(
            spacing: Space.s8,
            runSpacing: Space.s4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Icon(
                Icons.confirmation_number_outlined,
                size: 18,
                color: colors.text3,
              ),
              Text(
                'Reference ID ',
                style: text.bodySmall?.copyWith(color: colors.text2),
              ),
              StitchMonoBadge(text: appointment.referenceCode),
            ],
          ),
          if (appointment.reasonForVisit?.trim().isNotEmpty == true) ...[
            const SizedBox(height: Space.s12),
            Text(
              'Reason',
              style: text.labelMedium?.copyWith(color: colors.text2),
            ),
            const SizedBox(height: Space.s4),
            Text(appointment.reasonForVisit!, style: text.bodyMedium),
          ],
          if (appointment.status == 'Pending') ...[
            const SizedBox(height: Space.s16),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: updating ? null : onApprove,
                    icon: updating
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.check_rounded),
                    label: const Text('Approve'),
                  ),
                ),
                const SizedBox(width: Space.s8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: updating ? null : onReject,
                    icon: const Icon(Icons.close_rounded),
                    label: const Text('Reject'),
                  ),
                ),
              ],
            ),
          ] else if (appointment.canModify) ...[
            const SizedBox(height: Space.s12),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: updating ? null : onCancel,
                child: const Text('Cancel appointment'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

abstract final class _RequestCardFormat {
  static String date(String raw) {
    final parsed = DateTime.tryParse(raw);
    if (parsed == null) return raw;
    final now = toEatTime(DateTime.now().toUtc());
    final current = DateTime(now.year, now.month, now.day);
    final day = DateTime(parsed.year, parsed.month, parsed.day);
    final offset = day.difference(current).inDays;
    if (offset == 0) return 'Today';
    if (offset == 1) return 'Tomorrow';
    return '${parsed.day}/${parsed.month}/${parsed.year}';
  }

  static String time(String raw) => formatEthiopianTime(raw);
}
