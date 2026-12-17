import 'package:material_ui/material_ui.dart';

import '../../../design/stitch_widgets.dart';
import '../../../design/tokens.dart';
import '../data/checkin_api_client.dart';
import '../../../../core/utils/error_message.dart';

enum CheckInResultType { invalid, expired, redeemed, wrongFacility, wrongDate, valid, completed }

class CheckInResultScreen extends StatefulWidget {
  const CheckInResultScreen({
    super.key,
    required this.type,
    required this.accessToken,
    required this.api,
    required this.method,
    this.appointment,
    this.message,
    this.scannedCode,
  });

  final CheckInResultType type;
  final String accessToken;
  final CheckInGateway api;
  final String method;
  final Map<String, dynamic>? appointment;
  final String? message;
  final String? scannedCode;

  @override
  State<CheckInResultScreen> createState() => _CheckInResultScreenState();
}

class _CheckInResultScreenState extends State<CheckInResultScreen> {
  late CheckInResultType _type = widget.type;
  bool _busy = false;
  String? _message;

  ({String title, String subtitle, IconData icon, Color color}) _content(BuildContext context) {
    final colors = context.colors;
    switch (_type) {
      case CheckInResultType.invalid:
        return (title: 'Invalid QR Ticket', subtitle: 'This QR code could not be matched to a verified appointment. Ask the patient to confirm their ticket reference.', icon: Icons.qr_code_2_outlined, color: colors.danger);
      case CheckInResultType.expired:
        return (title: 'Expired Ticket', subtitle: 'The appointment window has passed. Check the scheduled date and time with the patient.', icon: Icons.event_busy_outlined, color: colors.danger);
      case CheckInResultType.redeemed:
        return (title: 'Already Checked In', subtitle: 'This ticket has already been used for check-in.', icon: Icons.task_alt_outlined, color: colors.text2);
      case CheckInResultType.wrongFacility:
        return (title: 'Wrong Facility', subtitle: 'This ticket is registered at a different healthcare facility.', icon: Icons.location_off_outlined, color: colors.danger);
      case CheckInResultType.wrongDate:
        return (title: 'Scheduled for Another Day', subtitle: 'This appointment is confirmed for a different date. Check the scheduled date below.', icon: Icons.calendar_month_outlined, color: colors.text2);
      case CheckInResultType.valid:
        return (title: 'Ready for Check-In', subtitle: 'The appointment is confirmed for today. Review the details and check in the patient.', icon: Icons.verified_outlined, color: colors.success);
      case CheckInResultType.completed:
        return (title: 'Check-In Complete', subtitle: 'The patient has been added to today’s facility queue.', icon: Icons.check_circle_outline, color: colors.success);
    }
  }

  Future<void> _checkIn() async {
    final id = widget.appointment?['appointmentId'] as String?;
    if (id == null || _busy) return;
    setState(() { _busy = true; _message = null; });
    try {
      await widget.api.checkIn(accessToken: widget.accessToken, appointmentId: id, method: widget.method);
      if (mounted) setState(() { _type = CheckInResultType.completed; _busy = false; });
    } catch (error) {
      if (!mounted) return;
      final code = error is CheckInApiException ? error.code : null;
      final alreadyUsed = error.toString().toLowerCase().contains('checked-in') ||
          error.toString().toLowerCase().contains('checked in');
      setState(() {
        _type = switch (code) {
          'QR_NOT_ACTIVE' => CheckInResultType.redeemed,
          'QR_EXPIRED' => CheckInResultType.expired,
          'WRONG_FACILITY' || 'QR_WRONG_FACILITY' => CheckInResultType.wrongFacility,
          'CHECK_IN_PROHIBITED' when alreadyUsed => CheckInResultType.redeemed,
          'CHECK_IN_PROHIBITED' => CheckInResultType.invalid,
          _ => _type,
        };
        _message = errorMessageOf(error);
        _busy = false;
      });
    }
  }

  void _close({required bool checkedIn}) => Navigator.of(context).pop({'checkedIn': checkedIn});

  String _time(String? raw) {
    if (raw == null || raw.isEmpty) return 'Time not available';
    final parts = raw.split(':');
    if (parts.length < 2) return raw;
    final hour = int.tryParse(parts[0]);
    if (hour == null) return raw;
    return '${hour % 12 == 0 ? 12 : hour % 12}:${parts[1]} ${hour >= 12 ? 'PM' : 'AM'}';
  }

  Widget _detail(BuildContext context, String label, String value) {
    final colors = context.colors;
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: Space.s8),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(width: 112, child: Text(label, style: text.bodySmall?.copyWith(color: colors.text2))),
        Expanded(child: Text(value, style: text.bodyMedium)),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final text = Theme.of(context).textTheme;
    final content = _content(context);
    final appt = widget.appointment ?? const <String, dynamic>{};
    final isSuccess = _type == CheckInResultType.valid || _type == CheckInResultType.completed;
    return Scaffold(
      body: SafeArea(
        top: false,
        child: MediConnectTealPage(
          header: MediConnectTealHeader(
            centerTitle: true,
            title: 'Ticket Verification',
            onBack: () => _close(checkedIn: _type == CheckInResultType.completed),
          ),
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Padding(
                padding: const EdgeInsets.all(Space.s20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
        Text('Reception desk', style: text.bodyMedium?.copyWith(color: colors.text2)),
        const SizedBox(height: Space.s20),
        Center(child: Container(width: 76, height: 76, decoration: BoxDecoration(color: colors.surface1, shape: BoxShape.circle, border: Border.all(color: colors.borderSubtle)), child: Icon(content.icon, size: 38, color: content.color))),
        const SizedBox(height: Space.s16),
        Text(content.title, textAlign: TextAlign.center, style: text.headlineSmall),
        const SizedBox(height: Space.s8),
        Text(widget.message ?? content.subtitle, textAlign: TextAlign.center, style: text.bodyMedium?.copyWith(color: colors.text2)),
        if (_message != null) ...[const SizedBox(height: Space.s8), Text(_message!, textAlign: TextAlign.center, style: text.bodySmall?.copyWith(color: colors.danger))],
        if (appt.isNotEmpty) ...[
          const SizedBox(height: Space.s24),
          DecoratedBox(decoration: BoxDecoration(color: colors.surface1, borderRadius: Radii.lg, border: Border.all(color: colors.borderSubtle)), child: Padding(padding: const EdgeInsets.all(Space.s16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text((appt['patientName'] as String?) ?? 'Patient', style: text.titleMedium),
            const SizedBox(height: Space.s8),
            _detail(context, 'Doctor', (appt['doctorName'] as String?) ?? 'Not available'),
            _detail(context, 'Department', (appt['departmentName'] as String?) ?? 'Not available'),
            _detail(context, 'Facility', (appt['facilityName'] as String?) ?? 'Not available'),
            _detail(context, 'Date & time', '${appt['appointmentDate'] ?? 'Date unavailable'} · ${_time(appt['startTime'] as String?)}'),
            _detail(context, 'Reference', (appt['referenceCode'] as String?) ?? widget.scannedCode ?? 'Not available'),
          ]))),
        ] else if (widget.scannedCode != null) ...[
          const SizedBox(height: Space.s16),
          Text('Scanned code', style: text.labelLarge),
          const SizedBox(height: Space.s4),
          SelectableText(widget.scannedCode!, style: text.bodySmall?.copyWith(color: colors.text2)),
        ],
        const SizedBox(height: Space.s24),
        if (_type == CheckInResultType.valid)
          FilledButton.icon(onPressed: _busy ? null : _checkIn, icon: _busy ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.how_to_reg_outlined), label: const Text('Check In Patient'))
        else
          FilledButton.icon(onPressed: () => _close(checkedIn: _type == CheckInResultType.completed), icon: Icon(isSuccess ? Icons.groups_outlined : Icons.qr_code_scanner_outlined), label: Text(_type == CheckInResultType.completed ? 'Return to Queue' : 'Scan Next Ticket')),
        if (!isSuccess) ...[
          const SizedBox(height: Space.s8),
          OutlinedButton.icon(onPressed: () => Navigator.of(context).pop({'checkedIn': false, 'manual': true}), icon: const Icon(Icons.keyboard_outlined), label: const Text('Enter ID Manually')),
        ],
        if (_type == CheckInResultType.completed) ...[
          const SizedBox(height: Space.s8),
          TextButton(onPressed: () => Navigator.of(context).pop({'checkedIn': true, 'scanNext': true}), child: const Text('Scan Next Ticket')),
        ],
        const SizedBox(height: Space.s8),
        TextButton(onPressed: () => _close(checkedIn: _type == CheckInResultType.completed), child: const Text('Return to Queue')),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
