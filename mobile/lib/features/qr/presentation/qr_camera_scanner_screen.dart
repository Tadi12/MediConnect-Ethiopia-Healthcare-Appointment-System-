import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/utils/error_message.dart';
import '../../../core/utils/ethiopian_calendar.dart';
import '../../../design/stitch_widgets.dart';
import '../../../design/tokens.dart';
import '../data/checkin_api_client.dart';
import 'checkin_result_screen.dart';

class QrCameraScannerScreen extends StatefulWidget {
  const QrCameraScannerScreen({
    super.key,
    required this.accessToken,
    required this.api,
    this.facilityId,
  });

  final String accessToken;
  final CheckInGateway api;
  final String? facilityId;

  @override
  State<QrCameraScannerScreen> createState() => _QrCameraScannerScreenState();
}

class _QrCameraScannerScreenState extends State<QrCameraScannerScreen> {
  final _controller = MobileScannerController();
  final _referenceController = TextEditingController();
  List<Map<String, dynamic>> _queue = const [];
  bool _loadingQueue = false;
  bool _busy = false;
  bool _torchOn = false;
  bool _didCheckIn = false;
  final _referenceFocus = FocusNode();
  String? _feedback;
  String? _queueError;

  @override
  void initState() {
    super.initState();
    _loadQueue();
  }

  @override
  void dispose() {
    _controller.dispose();
    _referenceController.dispose();
    _referenceFocus.dispose();
    super.dispose();
  }

  String _todayYmd() {
    final eat = toEatTime(DateTime.now().toUtc());
    return '${eat.year}-${eat.month.toString().padLeft(2, '0')}-${eat.day.toString().padLeft(2, '0')}';
  }

  Future<void> _loadQueue() async {
    final facilityId = widget.facilityId;
    if (facilityId == null || facilityId.isEmpty) return;
    setState(() {
      _loadingQueue = true;
      _queueError = null;
    });
    try {
      final queue = await widget.api.getDailyQueue(
        accessToken: widget.accessToken,
        facilityId: facilityId,
        dateYmd: _todayYmd(),
      );
      if (!mounted) return;
      setState(() {
        _queue = queue;
        _loadingQueue = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loadingQueue = false;
        _queueError = errorMessageOf(error);
      });
    }
  }

  Future<void> _toggleTorch() async {
    try {
      if (_controller.value.torchState == TorchState.unavailable) {
        if (mounted) {
          setState(
            () => _feedback = 'The flashlight is not available on this camera.',
          );
        }
        return;
      }
      await _controller.toggleTorch();
      if (mounted) setState(() => _torchOn = !_torchOn);
    } catch (_) {
      if (mounted) {
        setState(
          () => _feedback = 'The flashlight is not available on this camera.',
        );
      }
    }
  }

  Future<void> _onDetect(BarcodeCapture capture) async {
    if (_busy) return;
    final raw = capture.barcodes.firstOrNull?.rawValue;
    if (raw == null || raw.isEmpty) return;
    setState(() {
      _busy = true;
      _feedback = null;
    });
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) {
        throw const FormatException('This QR code does not contain a ticket.');
      }
      final payload = <String, dynamic>{
        ...decoded,
        if (widget.facilityId != null) 'staffFacilityId': widget.facilityId,
      };
      final result = await widget.api.verifyQr(
        accessToken: widget.accessToken,
        payload: payload,
      );
      final appointment = result['appointment'];
      if (appointment is! Map<String, dynamic>) {
        throw const FormatException('Ticket details could not be read.');
      }
      final appointmentDate = DateTime.tryParse(
        '${appointment['appointmentDate'] ?? ''}',
      );
      final today = DateTime.parse(_todayYmd());
      final type = appointmentDate != null && appointmentDate.isBefore(today)
          ? CheckInResultType.expired
          : appointmentDate != null && appointmentDate.isAfter(today)
          ? CheckInResultType.wrongDate
          : CheckInResultType.valid;
      await _showResult(type, appointment: appointment, method: 'QR_SCAN');
    } catch (error) {
      if (!mounted) return;
      final code = error is CheckInApiException ? error.code : null;
      final type = switch (code) {
        'QR_EXPIRED' => CheckInResultType.expired,
        'QR_WRONG_FACILITY' ||
        'WRONG_FACILITY' => CheckInResultType.wrongFacility,
        'QR_NOT_ACTIVE' => CheckInResultType.redeemed,
        _ => CheckInResultType.invalid,
      };
      await _showResult(
        type,
        method: 'QR_SCAN',
        message: error is FormatException
            ? error.message
            : errorMessageOf(error),
        scannedCode: raw,
      );
    }
  }

  Future<void> _showResult(
    CheckInResultType type, {
    Map<String, dynamic>? appointment,
    required String method,
    String? message,
    String? scannedCode,
  }) async {
    if (!mounted) return;
    try {
      await _controller.stop();
    } catch (_) {}
    if (!mounted) return;
    final result = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute<Map<String, dynamic>>(
        builder: (_) => CheckInResultScreen(
          type: type,
          accessToken: widget.accessToken,
          api: widget.api,
          method: method,
          appointment: appointment,
          message: message,
          scannedCode: scannedCode,
        ),
      ),
    );
    if (!mounted) return;
    if (result?['scanNext'] == true) _didCheckIn = true;
    if (result?['checkedIn'] == true && result?['scanNext'] != true) {
      Navigator.of(context).pop(<String, dynamic>{'checkedIn': true});
      return;
    }
    if (result?['manual'] == true) _referenceFocus.requestFocus();
    setState(() => _busy = false);
    try {
      await _controller.start();
    } catch (_) {}
  }

  void _verifyReference() {
    final reference = _referenceController.text.trim().toUpperCase();
    if (reference.isEmpty) {
      setState(() => _feedback = 'Enter the ticket reference ID.');
      return;
    }
    Map<String, dynamic>? appointment;
    for (final item in _queue) {
      if ((item['referenceCode'] as String?)?.toUpperCase() == reference) {
        appointment = item;
        break;
      }
    }
    if (appointment == null) {
      _showResult(
        CheckInResultType.invalid,
        method: 'MANUAL_FALLBACK',
        message:
            'No appointment with that reference was found in today’s queue.',
        scannedCode: reference,
      );
      return;
    }
    if (appointment['status'] != 'Confirmed') {
      _showResult(
        CheckInResultType.redeemed,
        appointment: appointment,
        method: 'MANUAL_FALLBACK',
      );
      return;
    }
    _showResult(
      CheckInResultType.valid,
      appointment: appointment,
      method: 'MANUAL_FALLBACK',
    );
  }

  Widget _inlineMessage(
    BuildContext context,
    String message, {
    bool error = true,
  }) {
    final colors = context.colors;
    final text = Theme.of(context).textTheme;
    final color = error ? colors.danger : colors.text2;
    return Row(
      children: [
        Icon(
          error ? Icons.info_outline : Icons.check_circle_outline,
          color: color,
          size: 20,
        ),
        const SizedBox(width: Space.s8),
        Expanded(
          child: Text(message, style: text.bodySmall?.copyWith(color: color)),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final text = Theme.of(context).textTheme;
    final facilityName = _queue
        .map((item) => item['facilityName'] as String?)
        .firstWhere(
          (name) => name != null && name.isNotEmpty,
          orElse: () => null,
        );

    return Scaffold(
      body: SafeArea(
        top: false,
        child: MediConnectTealPage(
          header: MediConnectTealHeader(
            centerTitle: true,
            title: 'Scan QR Ticket',
            onBack: () => Navigator.of(
              context,
            ).pop(<String, dynamic>{'checkedIn': _didCheckIn}),
            backTooltip: appStringsOf(context).t('Back to check-in queue'),
          ),
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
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
                Text(
                  '${facilityName ?? 'Healthcare facility'} · Reception desk',
                  style: text.bodyMedium?.copyWith(color: colors.text2),
                ),
                const SizedBox(height: Space.s12),
                Row(
                  children: [
                    Expanded(
                      child: Text('Scan QR Ticket', style: text.titleLarge),
                    ),
                    IconButton(
                      tooltip: _torchOn
                          ? 'Turn flashlight off'
                          : 'Turn flashlight on',
                      onPressed: _busy ? null : _toggleTorch,
                      icon: Icon(
                        _torchOn
                            ? Icons.flashlight_off_outlined
                            : Icons.flashlight_on_outlined,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: Space.s8),
                ClipRRect(
                  borderRadius: Radii.lg,
                  child: AspectRatio(
                    aspectRatio: 0.92,
                    child: Stack(
                      fit: StackFit.expand,
                      alignment: Alignment.center,
                      children: [
                        MobileScanner(
                          controller: _controller,
                          onDetect: _onDetect,
                          errorBuilder: (_, _, _) => ColoredBox(
                            color: colors.surface1,
                            child: Padding(
                              padding: const EdgeInsets.all(Space.s16),
                              child: Center(
                                child: Text(
                                  'Camera is unavailable. Enter the ticket reference below.',
                                  style: text.bodyMedium?.copyWith(
                                    color: colors.text1,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                              ),
                            ),
                          ),
                        ),
                        IgnorePointer(
                          child: Center(
                            child: Container(
                              width: MediaQuery.sizeOf(context).width < 420
                                  ? 244
                                  : 284,
                              height: MediaQuery.sizeOf(context).width < 420
                                  ? 244
                                  : 284,
                              decoration: BoxDecoration(
                                borderRadius: Radii.lg,
                                border: Border.all(
                                  color: colors.text1,
                                  width: 2,
                                ),
                              ),
                            ),
                          ),
                        ),
                        if (_busy)
                          const Center(child: CircularProgressIndicator()),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: Space.s12),
                Text(
                  'Position the QR code in the frame.',
                  style: text.titleSmall,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: Space.s4),
                Text(
                  'The ticket is checked against today’s facility schedule.',
                  style: text.bodySmall?.copyWith(color: colors.text2),
                  textAlign: TextAlign.center,
                ),
                if (_feedback != null) ...[
                  const SizedBox(height: Space.s12),
                  _inlineMessage(context, _feedback!),
                ],
                const SizedBox(height: Space.s20),
                Text('Manual Ticket Lookup', style: text.titleMedium),
                const SizedBox(height: Space.s8),
                TextField(
                  controller: _referenceController,
                  focusNode: _referenceFocus,
                  enabled: !_busy,
                  textCapitalization: TextCapitalization.characters,
                  decoration: InputDecoration(
                    labelText: appStringsOf(context).t('Ticket Reference ID'),
                    prefixIcon: Icon(Icons.confirmation_number_outlined),
                  ),
                  onSubmitted: (_) => _verifyReference(),
                ),
                const SizedBox(height: Space.s8),
                FilledButton.icon(
                  onPressed: _busy || _loadingQueue ? null : _verifyReference,
                  icon: const Icon(Icons.search_outlined),
                  label: const Text('Verify'),
                ),
                if (_queueError != null) ...[
                  const SizedBox(height: Space.s8),
                  _inlineMessage(context, _queueError!),
                  TextButton(
                    onPressed: _loadQueue,
                    child: const Text('Retry queue lookup'),
                  ),
                ],
                if (_loadingQueue) ...[
                  const SizedBox(height: Space.s8),
                  const LinearProgressIndicator(),
                ],
                const SizedBox(height: Space.s8),
                TextButton.icon(
                  onPressed: () =>
                      Navigator.of(context)
                          .pop(<String, dynamic>{'checkedIn': _didCheckIn}),
                  icon: const Icon(Icons.groups_outlined),
                  label: const Text("View Today's Queue"),
                ),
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
