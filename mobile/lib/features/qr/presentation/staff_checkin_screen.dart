import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../../../core/utils/ethiopian_calendar.dart';
import '../../../design/stitch_widgets.dart';
import '../../../design/tokens.dart';
import '../../auth/presentation/widgets/auth_feedback_banner.dart';
import '../data/checkin_api_client.dart';

class StaffCheckInScreen extends StatefulWidget {
  const StaffCheckInScreen({
    super.key,
    required this.accessToken,
    required this.api,
    this.facilityId,
  });

  final String accessToken;
  final CheckInGateway api;
  final String? facilityId;

  @override
  State<StaffCheckInScreen> createState() => _StaffCheckInScreenState();
}

class _StaffCheckInScreenState extends State<StaffCheckInScreen> {
  final _manualIdController = TextEditingController();
  final _qrPasteController = TextEditingController();
  bool _scanning = false;
  bool _busy = false;
  String? _verifiedAppointmentId;
  String? _verifiedSummary;
  String? _feedback;
  bool _feedbackSuccess = false;
  List<Map<String, dynamic>> _queue = const [];
  bool _loadingQueue = false;

  @override
  void initState() {
    super.initState();
    _loadQueue();
  }

  @override
  void didUpdateWidget(covariant StaffCheckInScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.facilityId != widget.facilityId) {
      _loadQueue();
    }
  }

  String _todayYmd() {
    final now = toEatTime(DateTime.now().toUtc());
    return '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
  }

  Future<void> _loadQueue() async {
    final fid = widget.facilityId;
    if (fid == null || fid.isEmpty || fid == '00000000-0000-0000-0000-000000000000') {
      return;
    }
    setState(() => _loadingQueue = true);
    try {
      final items = await widget.api.getDailyQueue(
        accessToken: widget.accessToken,
        facilityId: fid,
        dateYmd: _todayYmd(),
      );
      if (!mounted) return;
      setState(() {
        _queue = items;
        _loadingQueue = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadingQueue = false);
    }
  }

  @override
  void dispose() {
    _manualIdController.dispose();
    _qrPasteController.dispose();
    super.dispose();
  }

  Future<void> _handleQrRaw(String raw) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _scanning = false;
      _feedback = null;
    });
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final res = await widget.api.verifyQr(
        accessToken: widget.accessToken,
        payload: decoded,
      );
      final appt = res['appointment'] as Map<String, dynamic>;
      setState(() {
        _verifiedAppointmentId = appt['appointmentId'] as String;
        _verifiedSummary =
            '${appt['referenceCode']} · ${appt['appointmentDate']} ${appt['startTime']}';
        _feedback = 'Verified confirmed appointment.';
        _feedbackSuccess = true;
      });
    } catch (e) {
      setState(() {
        _feedback = e.toString().replaceFirst('Exception: ', '');
        _feedbackSuccess = false;
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirmCheckIn(String appointmentId, String method) async {
    setState(() {
      _busy = true;
      _feedback = null;
    });
    try {
      await widget.api.checkIn(
        accessToken: widget.accessToken,
        appointmentId: appointmentId,
        method: method,
      );
      setState(() {
        _verifiedAppointmentId = null;
        _verifiedSummary = null;
        _manualIdController.clear();
        _feedback = 'Patient checked in.';
        _feedbackSuccess = true;
      });
      await _loadQueue();
    } catch (e) {
      setState(() {
        _feedback = e.toString().replaceFirst('Exception: ', '');
        _feedbackSuccess = false;
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = context.colors;

    return LayoutBuilder(
      builder: (context, constraints) {
        final edge = constraints.maxWidth >= 600 ? Space.s24 : Space.s16;
        return SingleChildScrollView(
          padding: EdgeInsets.all(edge),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: (constraints.maxHeight - edge * 2)
                  .clamp(0.0, double.infinity),
            ),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Scan QR ticket', style: t.headlineSmall),
                  const SizedBox(height: Space.s4),
                  Text(
                    'Align the QR code inside the frame or enter an appointment ID.',
                    style: t.bodySmall?.copyWith(color: c.text2),
                  ),
                  const SizedBox(height: Space.s12),
                  Container(
                    padding: const EdgeInsets.all(Space.s12),
                    decoration: BoxDecoration(
                      color: c.primaryContainer,
                      borderRadius: Radii.md,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.verified_user_outlined,
                          size: 18,
                          color: c.onPrimaryContainer,
                        ),
                        const SizedBox(width: Space.s8),
                        Expanded(
                          child: Text(
                            'Check-in only · receptionists cannot approve or reject requests',
                            style: t.labelSmall
                                ?.copyWith(color: c.onPrimaryContainer),
                          ),
                        ),
                      ],
                    ),
                  ),
                  AnimatedSwitcher(
                    duration: AppMotion.fast,
                    switchInCurve: AppMotion.ease,
                    switchOutCurve: AppMotion.ease,
                    child: _feedback != null
                        ? Padding(
                            key: ValueKey(_feedback),
                            padding: const EdgeInsets.only(top: Space.s16),
                            child: AuthFeedbackBanner(
                              message: _feedback!,
                              isSuccess: _feedbackSuccess,
                            ),
                          )
                        : const SizedBox.shrink(),
                  ),
                  const SizedBox(height: Space.s20),
                  AnimatedSwitcher(
                    duration: AppMotion.fast,
                    switchInCurve: AppMotion.ease,
                    switchOutCurve: AppMotion.ease,
                    child: _scanning
                        ? Card(
                            key: const ValueKey('scanner'),
                            child: Padding(
                              padding: const EdgeInsets.all(Space.s12),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Row(
                                    children: [
                                      Icon(
                                        Icons.qr_code_scanner_outlined,
                                        size: 20,
                                        color: c.brand,
                                      ),
                                      const SizedBox(width: Space.s8),
                                      Expanded(
                                        child: Text(
                                          'Point camera at patient QR ticket',
                                          style: t.titleSmall,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: Space.s12),
                                  Container(
                                    decoration: BoxDecoration(
                                      borderRadius: Radii.md,
                                      border: Border.all(
                                        color: c.brand,
                                        width: 1.5,
                                      ),
                                    ),
                                    child: AspectRatio(
                                      aspectRatio: 1.4,
                                      child: ClipRRect(
                                        borderRadius: Radii.sm,
                                        child: MobileScanner(
                                          onDetect: (capture) {
                                            final code = capture
                                                .barcodes.firstOrNull?.rawValue;
                                            if (code != null) {
                                              _handleQrRaw(code);
                                            }
                                          },
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: Space.s12),
                                  OutlinedButton(
                                    onPressed: () =>
                                        setState(() => _scanning = false),
                                    child: const Text('Close camera'),
                                  ),
                                ],
                              ),
                            ),
                          )
                        : Column(
                            key: const ValueKey('manual-qr'),
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              FilledButton.icon(
                                onPressed: _busy
                                    ? null
                                    : () => setState(() => _scanning = true),
                                icon: const Icon(Icons.qr_code_scanner_outlined),
                                label: const Text('Scan QR ticket'),
                              ),
                              const SizedBox(height: Space.s12),
                              TextField(
                                controller: _qrPasteController,
                                decoration: const InputDecoration(
                                  labelText: 'Or paste QR payload JSON',
                                  prefixIcon: Icon(Icons.qr_code_outlined),
                                ),
                              ),
                              const SizedBox(height: Space.s8),
                              OutlinedButton(
                                onPressed: _busy
                                    ? null
                                    : () {
                                        final raw =
                                            _qrPasteController.text.trim();
                                        if (raw.isNotEmpty) _handleQrRaw(raw);
                                      },
                                child: const Text('Verify pasted QR'),
                              ),
                            ],
                          ),
                  ),
            if (_verifiedAppointmentId != null) ...[
              const SizedBox(height: Space.s16),
              StitchCard(
                borderColor: c.success,
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.verified_outlined,
                            size: 20,
                            color: c.success,
                          ),
                          const SizedBox(width: Space.s8),
                          Expanded(
                            child: Text('Valid appointment', style: t.titleMedium),
                          ),
                        ],
                      ),
                      const SizedBox(height: Space.s4),
                      Text(
                        _verifiedSummary ?? _verifiedAppointmentId!,
                        style: t.bodyLarge?.copyWith(
                          color: c.text2,
                          fontFeatures: AppType.tabular,
                        ),
                      ),
                      const SizedBox(height: Space.s12),
                      FilledButton(
                        onPressed: _busy
                            ? null
                            : () => _confirmCheckIn(
                                  _verifiedAppointmentId!,
                                  'QR_SCAN',
                                ),
                        child: const Text('Check In Patient'),
                      ),
                    ],
                  ),
                ),
            ],
            const SizedBox(height: Space.s24),
            Text('Manual fallback', style: t.titleMedium),
            const SizedBox(height: Space.s12),
            TextField(
              controller: _manualIdController,
              decoration: const InputDecoration(
                labelText: 'Appointment ID (UUID)',
                prefixIcon: Icon(Icons.edit_note_outlined),
              ),
            ),
            const SizedBox(height: Space.s12),
            OutlinedButton(
              onPressed: _busy
                  ? null
                  : () {
                      final id = _manualIdController.text.trim();
                      if (id.isNotEmpty) _confirmCheckIn(id, 'MANUAL_FALLBACK');
                    },
              child: const Text('Check in manually'),
            ),
            const SizedBox(height: Space.s24),
            Row(
              children: [
                Expanded(
                  child: Text("Today's confirmed queue", style: t.titleMedium),
                ),
                StitchIconButton(
                  tooltip: 'Refresh queue',
                  onPressed: _loadingQueue ? null : _loadQueue,
                  icon: Icons.refresh_rounded,
                ),
              ],
            ),
            const SizedBox(height: Space.s8),
            if (_loadingQueue)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: Space.s16),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_queue.isEmpty)
              const StitchEmptyState(
                icon: Icons.event_available_outlined,
                title: 'No confirmed visits today',
                subtitle: 'Confirmed appointments for today will appear here.',
              )
            else
              for (final item in _queue)
                Padding(
                  padding: const EdgeInsets.only(bottom: Space.s12),
                  child: StitchCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    (item['patientName'] as String?) ??
                                        (item['referenceCode'] as String?) ??
                                        'Patient',
                                    style: t.titleSmall,
                                  ),
                                  const SizedBox(height: Space.s4),
                                  Text(
                                    '${item['referenceCode'] ?? ''} · ${item['startTime'] ?? ''}',
                                    style: t.bodySmall?.copyWith(
                                      color: c.text2,
                                      fontFeatures: AppType.tabular,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: Space.s8),
                            StitchStatusBadge.forStatus(
                              (item['status'] as String?) ?? 'Confirmed',
                            ),
                          ],
                        ),
                        if (item['status'] == 'Confirmed' &&
                            item['appointmentId'] is String) ...[
                          const SizedBox(height: Space.s12),
                          OutlinedButton(
                            onPressed: _busy
                                ? null
                                : () => _confirmCheckIn(
                                      item['appointmentId'] as String,
                                      'MANUAL_FALLBACK',
                                    ),
                            child: const Text('Check in patient'),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
      },
    );
  }
}
