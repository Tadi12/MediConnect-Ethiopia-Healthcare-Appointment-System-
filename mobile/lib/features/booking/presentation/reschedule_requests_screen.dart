import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/utils/ethiopian_calendar.dart';
import '../../../design/skeletons.dart';
import '../../../design/stitch_widgets.dart';
import '../../../design/tokens.dart';
import '../../booking/data/appointment_actions_api_client.dart';
import '../../booking/domain/booking_models.dart';
import '../../../core/utils/error_message.dart';

class RescheduleRequestsScreen extends StatefulWidget {
  const RescheduleRequestsScreen({
    super.key,
    required this.accessToken,
    required this.receptionApi,
  });

  final String accessToken;
  final ReceptionGateway receptionApi;

  @override
  State<RescheduleRequestsScreen> createState() =>
      _RescheduleRequestsScreenState();
}

class _RescheduleRequestsScreenState extends State<RescheduleRequestsScreen> {
  List<RescheduleRequestItem> _items = const [];
  bool _loading = true;
  bool _failed = false;
  String? _feedback;
  bool _feedbackSuccess = false;
  final Set<String> _updatingIds = <String>{};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failed = false;
      _feedback = null;
    });
    try {
      final items = await widget.receptionApi.listReceptionRescheduleRequests(
        accessToken: widget.accessToken,
        status: 'Pending',
      );
      if (!mounted) return;
      setState(() {
        _items = items;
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

  Future<void> _decide(RescheduleRequestItem item, String status) async {
    if (_updatingIds.contains(item.requestId)) return;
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
            decoration: InputDecoration(
              labelText: appStringsOf(context).t('Reason for rejection'),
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

    setState(() => _updatingIds.add(item.requestId));
    try {
      await widget.receptionApi.decideReceptionRescheduleRequest(
        accessToken: widget.accessToken,
        requestId: item.requestId,
        status: status,
        rejectionReason: reason,
      );
      if (!mounted) return;
      setState(() {
        _updatingIds.remove(item.requestId);
        _items = _items
            .where((entry) => entry.requestId != item.requestId)
            .toList();
        _feedback = 'Reschedule request ${status.toLowerCase()}.';
        _feedbackSuccess = true;
      });
      unawaited(_load());
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _updatingIds.remove(item.requestId);
        _feedback = errorMessageOf(error);
        _feedbackSuccess = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final text = Theme.of(context).textTheme;

    return Scaffold(
      body: SafeArea(
        top: false,
        child: RefreshIndicator(
          onRefresh: _load,
          child: MediConnectTealPage(
            header: MediConnectTealHeader(
              centerTitle: true,
              title: 'Reschedule Requests',
              onBack: () => Navigator.of(context).maybePop(),
            ),
            body: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    Space.s16,
                    Space.s20,
                    Space.s16,
                    Space.s24,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
            if (_feedback != null) ...[
              Padding(
                padding: const EdgeInsets.only(bottom: Space.s12),
                child: Text(
                  _feedback!,
                  style: text.bodySmall?.copyWith(
                    color: _feedbackSuccess == true
                        ? colors.success
                        : colors.danger,
                  ),
                ),
              ),
            ],
            if (_loading)
              const StructuredListSkeleton(itemCount: 3)
            else if (_failed)
              StitchErrorState(
                title: 'Could not load reschedule requests',
                message: 'Check your connection and try again.',
                icon: Icons.wifi_off_rounded,
                retryLabel: 'Retry',
                onRetry: _load,
              )
            else if (_items.isEmpty)
              const StitchEmptyState(
                icon: Icons.schedule_outlined,
                title: 'No pending reschedule requests',
                subtitle: "Patients' reschedule requests will appear here.",
              )
            else
              ..._items.map(
                (item) => _RequestCard(
                  item: item,
                  updating: _updatingIds.contains(item.requestId),
                  onApprove: () => _decide(item, 'Approved'),
                  onReject: () => _decide(item, 'Rejected'),
                ),
              ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RequestCard extends StatelessWidget {
  const _RequestCard({
    required this.item,
    required this.updating,
    required this.onApprove,
    required this.onReject,
  });

  final RescheduleRequestItem item;
  final bool updating;
  final VoidCallback onApprove;
  final VoidCallback onReject;

  String _date(DateTime utc) {
    final eat = toEatTime(utc);
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    return '${months[eat.month - 1]} ${eat.day}, ${eat.year}';
  }

  String _time(DateTime utc) => formatEthiopianTimeUtc(utc);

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
                      '${_date(item.newSlotStartUtc)} · ${formatEthiopianTimeRange(eatClockString(item.newSlotStartUtc), eatClockString(item.newSlotEndUtc))}',
                      style: text.bodySmall?.copyWith(color: colors.text2),
                    ),
                    const SizedBox(height: Space.s4),
                    Text(
                      'From ${_date(item.oldSlotStartUtc)} · ${_time(item.oldSlotStartUtc)}',
                      style: text.labelSmall?.copyWith(color: colors.text2),
                    ),
                    const SizedBox(height: Space.s2),
                    Text(
                      'Reference: ${item.referenceCode}',
                      style: text.labelSmall?.copyWith(color: colors.text2),
                    ),
                    if (item.reason?.trim().isNotEmpty == true) ...[
                      const SizedBox(height: Space.s8),
                      Text(
                        'Patient reason: ${item.reason!.trim()}',
                        style: text.bodySmall?.copyWith(color: colors.text1),
                      ),
                    ],
                  ],
                ),
              ),
              StitchStatusBadge(
                label: appStringsOf(context).t('Pending'),
                tone: StitchBadgeTone.warning,
              ),
            ],
          ),
          const SizedBox(height: Space.s16),
          Row(
            children: [
              Expanded(
                child: FilledButton(
                  onPressed: updating ? null : onApprove,
                  child: updating
                      ? const SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Approve'),
                ),
              ),
              const SizedBox(width: Space.s8),
              Expanded(
                child: OutlinedButton(
                  onPressed: updating ? null : onReject,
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
