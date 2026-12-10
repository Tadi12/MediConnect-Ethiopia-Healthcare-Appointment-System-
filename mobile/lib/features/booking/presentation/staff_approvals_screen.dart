import 'package:flutter/material.dart';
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
              children: [
                Expanded(
                  child: Text('Approvals & active visits', style: t.headlineSmall),
                ),
                Semantics(
                  label: 'Refresh',
                  button: true,
                  child: IconButton(
                    tooltip: 'Refresh',
                    onPressed: _load,
                    icon: const Icon(Icons.refresh_outlined),
                  ),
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
                  ? const Padding(
                      key: ValueKey('loading'),
                      padding: EdgeInsets.symmetric(vertical: Space.s32),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  : _items.isEmpty
                      ? Card(
                          key: const ValueKey('empty'),
                          child: Padding(
                            padding: const EdgeInsets.all(Space.s16),
                            child: Text(
                              'No pending approvals or checked-in visits.',
                              style: t.bodyMedium?.copyWith(color: c.text2),
                            ),
                          ),
                        )
                      : Column(
                          key: ValueKey('items-${_items.length}'),
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: _items
                              .map(
                                (appt) => Padding(
                                  padding:
                                      const EdgeInsets.only(bottom: Space.s12),
                                  child: Card(
                                    child: Padding(
                                      padding: const EdgeInsets.all(Space.s16),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Wrap(
                                            spacing: Space.s12,
                                            runSpacing: Space.s4,
                                            crossAxisAlignment:
                                                WrapCrossAlignment.center,
                                            children: [
                                              Text(appt.status,
                                                  style: t.titleSmall),
                                              Text(
                                                appt.referenceCode,
                                                style: t.bodySmall?.copyWith(
                                                  color: c.text3,
                                                  fontFeatures: AppType.tabular,
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: Space.s8),
                          Text(
                            '${appt.appointmentDate} · ${appt.startTime} - ${appt.endTime}',
                            style: t.bodyLarge?.copyWith(
                              fontFeatures: AppType.tabular,
                            ),
                          ),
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
                                  onPressed: () => _updateStatus(
                                    appt,
                                    'Rejected',
                                    rejectionReason: 'Slot unavailable',
                                  ),
                                  child: const Text('Reject'),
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
