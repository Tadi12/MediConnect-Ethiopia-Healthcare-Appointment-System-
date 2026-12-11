import 'package:material_ui/material_ui.dart';
import '../../../design/stitch_widgets.dart';
import '../../../design/tokens.dart';
import '../../auth/presentation/widgets/auth_feedback_banner.dart';
import '../../booking/data/booking_api_client.dart';
import '../../booking/domain/booking_models.dart';

class StaffApprovalsScreen extends StatefulWidget {
  const StaffApprovalsScreen({
    super.key,
    required this.accessToken,
    required this.api,
    this.initialItems,
  });

  final String accessToken;
  final BookingGateway api;
  final List<AppointmentItem>? initialItems;

  @override
  State<StaffApprovalsScreen> createState() => _StaffApprovalsScreenState();
}

class _StaffApprovalsScreenState extends State<StaffApprovalsScreen> {
  List<AppointmentItem> _items = [];
  bool _loading = true;
  String? _feedback;
  bool _feedbackSuccess = false;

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

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _feedback = null;
    });
    try {
      final list = await widget.api.getStaffQueue(accessToken: widget.accessToken);
      if (!mounted) return;
      setState(() {
        _items = list;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _feedback = 'Could not load facility queue. Try again.';
        _feedbackSuccess = false;
      });
    }
  }

  Future<void> _updateStatus(
    AppointmentItem appt,
    String status, {
    String? rejectionReason,
  }) async {
    try {
      await widget.api.updateStatus(
        accessToken: widget.accessToken,
        appointmentId: appt.appointmentId,
        status: status,
        rejectionReason: rejectionReason,
      );
      if (!mounted) return;
      setState(() {
        _feedback = 'Appointment updated to $status.';
        _feedbackSuccess = true;
      });
      await _load();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _feedback = e.toString().replaceFirst('Exception: ', '');
        _feedbackSuccess = false;
      });
    }
  }

  Future<void> _openRejectSheet(AppointmentItem appt) async {
    final reasonController = TextEditingController();
    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (sheetCtx) {
        final t = Theme.of(sheetCtx).textTheme;
        final c = sheetCtx.colors;
        return Padding(
          padding: EdgeInsets.fromLTRB(
            Space.s16,
            0,
            Space.s16,
            Space.s16 +
                MediaQuery.viewPaddingOf(sheetCtx).bottom +
                MediaQuery.viewInsetsOf(sheetCtx).bottom,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Reject this request?', style: t.titleLarge),
                const SizedBox(height: Space.s4),
                Text(
                  '${appt.patientName ?? appt.referenceCode} · ${appt.appointmentDate} ${appt.startTime}',
                  style: t.bodySmall?.copyWith(
                    color: c.text2,
                    fontFeatures: AppType.tabular,
                  ),
                ),
                const SizedBox(height: Space.s16),
                TextField(
                  controller: reasonController,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Rejection reason (optional)',
                    hintText: 'e.g. Slot unavailable, please pick another day',
                  ),
                ),
                const SizedBox(height: Space.s16),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.of(sheetCtx).pop(false),
                        child: const Text('Keep request'),
                      ),
                    ),
                    const SizedBox(width: Space.s12),
                    Expanded(
                      child: FilledButton(
                        onPressed: () => Navigator.of(sheetCtx).pop(true),
                        child: const Text('Reject'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
    final reason = reasonController.text.trim();
    reasonController.dispose();
    if (confirmed == true && mounted) {
      await _updateStatus(
        appt,
        'Rejected',
        rejectionReason: reason.isEmpty ? 'Slot unavailable' : reason,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = context.colors;

    return LayoutBuilder(
      builder: (context, constraints) {
        final edge = constraints.maxWidth >= 600 ? Space.s24 : Space.s16;
        return ListView(
          padding: EdgeInsets.all(edge),
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Pending requests', style: t.headlineSmall),
                      const SizedBox(height: Space.s2),
                      Text(
                        'Showing only requests assigned to you',
                        style: t.bodySmall?.copyWith(color: c.text2),
                      ),
                    ],
                  ),
                ),
                StitchIconButton(
                  tooltip: 'Refresh',
                  onPressed: _load,
                  icon: Icons.refresh_rounded,
                ),
              ],
            ),
            const SizedBox(height: Space.s12),
            AnimatedSwitcher(
              duration: AppMotion.fast,
              switchInCurve: AppMotion.ease,
              switchOutCurve: AppMotion.ease,
              child: _feedback != null
                  ? Padding(
                      key: ValueKey(_feedback),
                      padding: const EdgeInsets.only(bottom: Space.s12),
                      child: AuthFeedbackBanner(
                        message: _feedback!,
                        isSuccess: _feedbackSuccess,
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
            AnimatedSwitcher(
              duration: AppMotion.fast,
              switchInCurve: AppMotion.ease,
              switchOutCurve: AppMotion.ease,
              child: _loading
                  ? const Column(
                      key: ValueKey('loading'),
                      children: [
                        StitchSkeletonCard(),
                        SizedBox(height: Space.s12),
                        StitchSkeletonCard(),
                      ],
                    )
                  : _items.isEmpty
                      ? const StitchEmptyState(
                          key: ValueKey('empty'),
                          icon: Icons.inbox_outlined,
                          title: 'No pending requests',
                          subtitle:
                              'No pending approvals or checked-in visits assigned to you.',
                        )
                      : Column(
                          key: ValueKey('items-${_items.length}'),
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: _items
                              .map(
                                (appt) => Padding(
                                  padding:
                                      const EdgeInsets.only(bottom: Space.s12),
                                  child: StitchCard(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            StitchAvatar(
                                              name: appt.patientName ??
                                                  appt.referenceCode,
                                              size: 44,
                                            ),
                                            const SizedBox(width: Space.s12),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    appt.patientName ??
                                                        appt.referenceCode,
                                                    style: t.titleSmall,
                                                  ),
                                                  const SizedBox(
                                                    height: Space.s2,
                                                  ),
                                                  Row(
                                                    children: [
                                                      StitchMonoBadge(
                                                        text:
                                                            appt.referenceCode,
                                                      ),
                                                      const SizedBox(
                                                        width: Space.s8,
                                                      ),
                                                      Flexible(
                                                        child: Text(
                                                          appt.visitType,
                                                          style: t.bodySmall
                                                              ?.copyWith(
                                                            color: c.text2,
                                                          ),
                                                          overflow: TextOverflow
                                                              .ellipsis,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ],
                                              ),
                                            ),
                                            const SizedBox(width: Space.s8),
                                            StitchStatusBadge.forStatus(
                                              appt.status,
                                            ),
                                          ],
                                        ),
                                          const SizedBox(height: Space.s12),
                          Text(
                            '${appt.appointmentDate} · ${appt.startTime} - ${appt.endTime}',
                            style: t.bodyLarge?.copyWith(
                              fontFeatures: AppType.tabular,
                            ),
                          ),
                          if (appt.reasonForVisit != null &&
                              appt.reasonForVisit!.isNotEmpty) ...[
                            const SizedBox(height: Space.s4),
                            Text(
                              'Reason: ${appt.reasonForVisit}',
                              style: t.bodySmall?.copyWith(color: c.text2),
                            ),
                          ],
                          const SizedBox(height: Space.s12),
                          Wrap(
                            spacing: Space.s8,
                            runSpacing: Space.s8,
                            children: [
                              if (appt.status == 'Pending') ...[
                                FilledButton(
                                  onPressed: () =>
                                      _updateStatus(appt, 'Confirmed'),
                                  child: const Text('Approve'),
                                ),
                                OutlinedButton(
                                  onPressed: () => _openRejectSheet(appt),
                                  child: const Text('Reject'),
                                ),
                              ],
                              if (appt.status == 'Confirmed') ...[
                                OutlinedButton(
                                  onPressed: () =>
                                      _updateStatus(appt, 'Missed'),
                                  child: const Text('Mark no-show'),
                                ),
                              ],
                              if (appt.status == 'Checked-In') ...[
                                FilledButton(
                                  onPressed: () =>
                                      _updateStatus(appt, 'Completed'),
                                  child: const Text('Mark completed'),
                                ),
                                OutlinedButton(
                                  onPressed: () =>
                                      _updateStatus(appt, 'Missed'),
                                  child: const Text('Mark no-show'),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                              )
                              .toList(),
                        ),
            ),
          ],
        );
      },
    );
  }
}
