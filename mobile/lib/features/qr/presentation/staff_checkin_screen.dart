import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/utils/ethiopian_calendar.dart';
import '../../../design/stitch_widgets.dart';
import '../../../design/tokens.dart';
import '../data/checkin_api_client.dart';
import 'checkin_result_screen.dart';
import 'qr_camera_scanner_screen.dart';
import '../../../core/utils/error_message.dart';

class StaffCheckInScreen extends StatefulWidget {
  const StaffCheckInScreen({
    super.key,
    required this.accessToken,
    required this.api,
    this.facilityId,
    this.onOpenNotifications,
    this.hasUnreadNotifications = false,
  });

  final String accessToken;
  final CheckInGateway api;
  final String? facilityId;
  final VoidCallback? onOpenNotifications;
  final bool hasUnreadNotifications;

  @override
  State<StaffCheckInScreen> createState() => _StaffCheckInScreenState();
}

class _StaffCheckInScreenState extends State<StaffCheckInScreen> {
  final _referenceController = TextEditingController();
  bool _verifyingReference = false;
  bool _confirmingCheckIn = false;
  bool get _busy => _verifyingReference || _confirmingCheckIn;
  bool _loadingQueue = false;
  List<Map<String, dynamic>> _queue = const [];
  Map<String, dynamic>? _verifiedAppointment;
  String? _feedback;
  bool _feedbackSuccess = false;
  String? _queueError;
  final String _verificationMethod = 'QR_SCAN';

  @override
  void initState() {
    super.initState();
    _loadQueue();
  }

  @override
  void didUpdateWidget(covariant StaffCheckInScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.facilityId != widget.facilityId) _loadQueue();
  }

  @override
  void dispose() {
    _referenceController.dispose();
    super.dispose();
  }

  String _todayYmd() {
    final eat = toEatTime(DateTime.now().toUtc());
    return '${eat.year}-${eat.month.toString().padLeft(2, '0')}-${eat.day.toString().padLeft(2, '0')}';
  }

  Future<void> _loadQueue() async {
    final facilityId = widget.facilityId;
    if (facilityId == null ||
        facilityId.isEmpty ||
        facilityId == '00000000-0000-0000-0000-000000000000') {
      if (mounted) {
        setState(() {
          _queue = const [];
          _queueError = null;
          _loadingQueue = false;
        });
      }
      return;
    }
    setState(() {
      _loadingQueue = true;
      _queueError = null;
    });
    try {
      final items = await widget.api.getDailyQueue(
        accessToken: widget.accessToken,
        facilityId: facilityId,
        dateYmd: _todayYmd(),
      );
      if (!mounted) return;
      setState(() {
        _queue = items;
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

  Future<void> _openScanner() async {
    final result = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute<Map<String, dynamic>>(
        builder: (_) => QrCameraScannerScreen(
          accessToken: widget.accessToken,
          api: widget.api,
          facilityId: widget.facilityId,
        ),
      ),
    );
    if (!mounted || result == null) return;
    if (result['checkedIn'] == true) {
      setState(() {
        _feedback = 'Patient checked in.';
        _feedbackSuccess = true;
        _verifiedAppointment = null;
      });
      await _loadQueue();
    }
  }

  Future<void> _verifyReference() async {
    final reference = _referenceController.text.trim().toUpperCase();
    if (reference.isEmpty) {
      setState(() {
        _feedback = 'Enter the ticket reference ID.';
        _feedbackSuccess = false;
      });
      return;
    }
    if (_busy) return;
    setState(() {
      _verifyingReference = true;
      _feedback = null;
    });
    try {
      final result = await widget.api.verifyReference(
        accessToken: widget.accessToken,
        referenceCode: reference,
      );
      if (!mounted) return;
      final appointment =
          (result['appointment'] as Map<String, dynamic>?) ?? const {};
      final date = DateTime.tryParse('${appointment['appointmentDate'] ?? ''}');
      final today = DateTime.parse(_todayYmd());
      final type = date != null && date.isBefore(today)
          ? CheckInResultType.expired
          : date != null && date.isAfter(today)
          ? CheckInResultType.wrongDate
          : CheckInResultType.valid;
      await _showCheckInResult(
        type,
        appointment: appointment,
        method: 'MANUAL_FALLBACK',
      );
    } on CheckInApiException catch (error) {
      if (!mounted) return;
      final type = switch (error.code) {
        'ALREADY_CHECKED_IN' => CheckInResultType.redeemed,
        'WRONG_FACILITY' => CheckInResultType.wrongFacility,
        _ => CheckInResultType.invalid,
      };
      await _showCheckInResult(
        type,
        message: error.message,
        scannedCode: reference,
      );
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _feedback = errorMessageOf(error);
        _feedbackSuccess = false;
      });
    } finally {
      if (mounted) setState(() => _verifyingReference = false);
    }
  }

  Future<void> _showCheckInResult(
    CheckInResultType type, {
    Map<String, dynamic>? appointment,
    String method = 'QR_SCAN',
    String? message,
    String? scannedCode,
  }) async {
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
    if (result?['checkedIn'] == true) {
      setState(() {
        _feedback = 'Patient checked in.';
        _feedbackSuccess = true;
        _verifiedAppointment = null;
      });
      await _loadQueue();
    }
  }

  Future<void> _confirmCheckIn(
    Map<String, dynamic> appointment,
    String method,
  ) async {
    if (_busy) return;
    setState(() => _confirmingCheckIn = true);
    await _showCheckInResult(
      CheckInResultType.valid,
      appointment: appointment,
      method: method,
    );
    if (mounted) {
      setState(() {
        _confirmingCheckIn = false;
        _verifiedAppointment = null;
        _referenceController.clear();
      });
    }
  }

  Widget _panel(
    BuildContext context, {
    required Widget child,
    EdgeInsetsGeometry? padding,
  }) {
    final colors = context.colors;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface1,
        borderRadius: Radii.lg,
        border: Border.all(color: colors.borderSubtle),
      ),
      child: Padding(
        padding: padding ?? const EdgeInsets.all(Space.s16),
        child: child,
      ),
    );
  }

  String _timeLabel(String raw, [String languageCode = 'en']) =>
      formatEthiopianTime(raw, languageCode: languageCode);

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final text = Theme.of(context).textTheme;
    final checkedInCount = _queue
        .where((item) => item['status'] == 'Checked-In')
        .length;
    final facilityName = _queue
        .map((item) => item['facilityName'] as String?)
        .firstWhere(
          (name) => name != null && name.isNotEmpty,
          orElse: () => null,
        );
    final s = AppStrings(context.watch<AppSettingsCubit>().state.language);
    final verified = _verifiedAppointment;

    return MediConnectTealPage(
      header: MediConnectTealHeader(
        title: s.t('Front Desk Check-In'),
        subtitle: '${facilityName ?? s.t('Reception desk')} · ${s.t('Reception')}',
        onOpenNotifications: widget.onOpenNotifications,
        hasUnreadNotifications: widget.hasUnreadNotifications,
        actions: [
          StitchIconButton(
            icon: Icons.refresh_rounded,
            tooltip: s.t('Refresh queue'),
            onPressed: _loadingQueue ? null : _loadQueue,
            onTeal: true,
            visualSize: 40,
            iconSize: 20,
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              Space.s16,
              Space.s20,
              Space.s16,
              Space.s32,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
            Text(
              s.pick(
                en: 'Check in a patient',
                am: 'ታካሚን ያስገቡ',
                om: 'Dhukkubsataa galchi',
                ti: 'ሕሙም ኣእቱ',
              ),
              style: text.titleMedium,
            ),
            const SizedBox(height: Space.s8),
            _panel(
              context,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FilledButton.icon(
                    onPressed: _busy ? null : _openScanner,
                    icon: const Icon(Icons.qr_code_scanner_outlined),
                    label: Text(
                      s.pick(
                        en: 'Scan QR Ticket',
                        am: 'QR ቲኬት ይቃኙ',
                        om: 'Tikkeetii QR iskaanii godhi',
                        ti: 'ትኬት QR ስካን ግበር',
                      ),
                    ),
                  ),
                  const SizedBox(height: Space.s16),
                  TextField(
                    controller: _referenceController,
                    enabled: !_busy,
                    textCapitalization: TextCapitalization.characters,
                    decoration: InputDecoration(
                      labelText: s.t('Ticket Reference ID'),
                      prefixIcon: Icon(Icons.confirmation_number_outlined),
                    ),
                    onSubmitted: (_) => _verifyReference(),
                  ),
                  const SizedBox(height: Space.s8),
                  OutlinedButton.icon(
                    onPressed: _busy ? null : _verifyReference,
                    icon: _verifyingReference
                        ? const SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.search_outlined),
                    label: Text(
                      _verifyingReference
                          ? 'Verifying…'
                          : 'Verify Reference ID',
                    ),
                  ),
                ],
              ),
            ),
            if (_feedback != null) ...[
              const SizedBox(height: Space.s12),
              Row(
                children: [
                  Icon(
                    _feedbackSuccess
                        ? Icons.check_circle_outline
                        : Icons.info_outline,
                    color: _feedbackSuccess ? colors.success : colors.danger,
                    size: 20,
                  ),
                  const SizedBox(width: Space.s8),
                  Expanded(
                    child: Text(
                      _feedback!,
                      style: text.bodySmall?.copyWith(
                        color: _feedbackSuccess
                            ? colors.success
                            : colors.danger,
                      ),
                    ),
                  ),
                ],
              ),
            ],
            if (verified != null) ...[
              const SizedBox(height: Space.s16),
              _panel(
                context,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.verified_outlined,
                          color: colors.success,
                          size: 20,
                        ),
                        const SizedBox(width: Space.s8),
                        Expanded(
                          child: Text(
                            'Confirmed appointment',
                            style: text.titleSmall,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: Space.s12),
                    Text(
                      (verified['patientName'] as String?) ?? 'Patient',
                      style: text.titleMedium,
                    ),
                    const SizedBox(height: Space.s4),
                    Text(
                      [
                        (verified['doctorName'] as String?) ?? 'Doctor',
                        (verified['departmentName'] as String?) ?? '',
                      ].where((value) => value.isNotEmpty).join(' · '),
                      style: text.bodyMedium?.copyWith(color: colors.text2),
                    ),
                    const SizedBox(height: Space.s12),
                    Text(
                      'Ticket reference',
                      style: text.bodySmall?.copyWith(color: colors.text2),
                    ),
                    const SizedBox(height: Space.s4),
                    Text(
                      (verified['referenceCode'] as String?) ?? '',
                      style: text.titleSmall?.copyWith(
                        fontFeatures: AppType.tabular,
                      ),
                    ),
                    const SizedBox(height: Space.s4),
                    Text(
                      '${verified['appointmentDate'] ?? _todayYmd()} · ${_timeLabel((verified['startTime'] as String?) ?? '', s.lang.name)}',
                      style: text.bodyMedium?.copyWith(
                        color: colors.text2,
                        fontFeatures: AppType.tabular,
                      ),
                    ),
                    const SizedBox(height: Space.s16),
                    FilledButton.icon(
                      onPressed: _busy
                          ? null
                          : () =>
                                _confirmCheckIn(verified, _verificationMethod),
                      icon: _confirmingCheckIn
                          ? const SizedBox.square(
                              dimension: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.how_to_reg_outlined),
                      label: const Text('Check In Patient'),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: Space.s24),
            Row(
              children: [
                Expanded(child: Text('Daily Queue', style: text.titleLarge)),
                IconButton(
                  tooltip: s.t('Refresh queue'),
                  onPressed: _loadingQueue ? null : _loadQueue,
                  icon: const Icon(Icons.refresh_outlined),
                ),
              ],
            ),
            Text(
              '$checkedInCount of ${_queue.length} checked in today',
              style: text.bodyMedium?.copyWith(
                color: colors.text2,
                fontFeatures: AppType.tabular,
              ),
            ),
            const SizedBox(height: Space.s8),
            if (_loadingQueue)
              const StitchSkeletonCard()
            else if (_queueError != null)
              _panel(
                context,
                child: Column(
                  children: [
                    Text(
                      _queueError!,
                      textAlign: TextAlign.center,
                      style: text.bodyMedium,
                    ),
                    const SizedBox(height: Space.s8),
                    OutlinedButton(
                      onPressed: _loadQueue,
                      child: Text(s.t('Retry')),
                    ),
                  ],
                ),
              )
            else if (_queue.isEmpty)
              StitchEmptyState(
                icon: Icons.event_available_outlined,
                title: s.pick(
                  en: 'No confirmed visits today',
                  am: 'ዛሬ የተረጋገጠ ጉብኝት የለም',
                  om: 'Har\'a daawwannaan mirkanaa\'e hin jiru',
                  ti: 'ሎሚ ዝተረጋገጸ ምብጻሕ የለን',
                ),
                subtitle: s.pick(
                  en: 'Confirmed appointments for today will appear here.',
                  am: 'ለዛሬ የተረጋገጡ ቀጠሮዎች እዚህ ይታያሉ።',
                  om: 'Beellamoonni har\'aaf mirkanaa\'an asitti mul\'atu.',
                  ti: 'ንሎሚ ዝተረጋገጹ ቆጸራታት ኣብዚ ክረኣዩ እዮም።',
                ),
              )
            else
              for (var index = 0; index < _queue.length; index++) ...[
                if (index > 0) const SizedBox(height: Space.s8),
                _queueRow(context, _queue[index]),
              ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _queueRow(BuildContext context, Map<String, dynamic> item) {
    final colors = context.colors;
    final text = Theme.of(context).textTheme;
    final checkedIn = item['status'] == 'Checked-In';
    return _panel(
      context,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          StitchAvatar(
            name: (item['patientName'] as String?) ?? 'Patient',
            size: 42,
          ),
          const SizedBox(width: Space.s12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  (item['patientName'] as String?) ?? 'Patient',
                  style: text.titleSmall,
                ),
                const SizedBox(height: Space.s4),
                Text(
                  '${_timeLabel((item['startTime'] as String?) ?? '', appStringsOf(context).lang.name)} · ${(item['doctorName'] as String?) ?? 'Doctor'}',
                  style: text.bodySmall?.copyWith(
                    color: colors.text2,
                    fontFeatures: AppType.tabular,
                  ),
                ),
                const SizedBox(height: Space.s4),
                Text(
                  (item['referenceCode'] as String?) ?? '',
                  style: text.bodySmall?.copyWith(color: colors.text3),
                ),
              ],
            ),
          ),
          const SizedBox(width: Space.s8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Icon(
                checkedIn
                    ? Icons.check_circle_outline
                    : Icons.schedule_outlined,
                color: checkedIn ? colors.success : colors.text3,
                size: 20,
              ),
              const SizedBox(height: Space.s4),
              Text(
                checkedIn ? 'Checked-In' : 'Confirmed',
                style: text.bodySmall?.copyWith(
                  color: checkedIn ? colors.success : colors.text2,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
