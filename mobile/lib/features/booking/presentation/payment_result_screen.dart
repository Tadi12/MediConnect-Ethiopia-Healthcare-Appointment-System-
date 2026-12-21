import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/services/payment_deep_link_service.dart';
import '../../../core/utils/error_message.dart';
import '../../../design/stitch_widgets.dart';
import '../../../design/tokens.dart';
import '../data/booking_api_client.dart';
import '../data/payment_api_client.dart';
import '../domain/booking_models.dart';
import 'payment_screen.dart';

enum _ResultPhase { loading, success, pending, failed, cancelled, invalid, error }

class PaymentResultScreen extends StatefulWidget {
  const PaymentResultScreen({
    super.key,
    required this.accessToken,
    required this.txRef,
    this.linkError,
    this.api,
    this.bookingApi,
  });

  final String accessToken;
  final String txRef;
  final String? linkError;
  final ChapaPaymentGateway? api;
  final BookingGateway? bookingApi;

  @override
  State<PaymentResultScreen> createState() => _PaymentResultScreenState();
}

class _PaymentResultScreenState extends State<PaymentResultScreen> {
  _ResultPhase _phase = _ResultPhase.loading;
  PaymentItem? _payment;
  AppointmentItem? _appointment;
  String? _error;

  ChapaPaymentGateway get _api => widget.api ?? PaymentApiClient();

  @override
  void initState() {
    super.initState();
    if (widget.linkError != null) {
      _phase = _ResultPhase.invalid;
      _error = widget.linkError;
    } else {
      _verify();
    }
  }

  Future<void> _verify() async {
    setState(() {
      _phase = _ResultPhase.loading;
      _error = null;
    });
    try {
      final payment = await _api.verifyChapaTransaction(
        accessToken: widget.accessToken,
        txRef: widget.txRef,
      );
      if (!mounted) return;
      PaymentResultSignal.notifyPaymentUpdated();
      final status = payment.status.toUpperCase();
      setState(() {
        _payment = payment;
        _phase = status == 'SUCCEEDED'
            ? _ResultPhase.success
            : status == 'PENDING' || status == 'CREATED'
            ? _ResultPhase.pending
            : status == 'CANCELLED'
            ? _ResultPhase.cancelled
            : _ResultPhase.failed;
      });
      if (status == 'SUCCEEDED') {
        unawaited(_loadAppointment());
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _phase = _ResultPhase.error;
        _error = errorMessageOf(e);
      });
    }
  }

  Future<void> _loadAppointment() async {
    final api = widget.bookingApi;
    final payment = _payment;
    if (api == null || payment == null) return;
    final appointmentId = payment.appointmentId;
    if (appointmentId.isEmpty) return;
    try {
      final items = await api.getMyAppointments(accessToken: widget.accessToken);
      final matches = items
          .where((item) => item.appointmentId == appointmentId)
          .toList();
      if (matches.isNotEmpty && mounted) {
        setState(() => _appointment = matches.first);
      }
    } catch (_) {
      // Best-effort: the appointment reference still provides a fallback QR.
    }
  }

  String get _resolvedQrData {
    final appointment = _appointment;
    if (appointment?.qrPayload != null) {
      return jsonEncode(appointment!.qrPayload);
    }
    if (appointment?.qrTokenHash != null &&
        appointment!.qrTokenHash!.isNotEmpty) {
      return appointment.qrTokenHash!;
    }
    final payment = _payment;
    final reference = payment?.appointmentReference;
    if (reference != null && reference.isNotEmpty) return reference;
    if (payment != null && payment.appointmentId.isNotEmpty) {
      return payment.appointmentId;
    }
    return widget.txRef;
  }

  String _formatAmount(double amount) {
    final value = amount == amount.roundToDouble()
        ? amount.toInt().toString()
        : amount.toStringAsFixed(2);
    return '$value ETB';
  }

  void _returnToAppointments() {
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  void _retryPayment() {
    final payment = _payment;
    if (payment == null) return;
    final gateway = _api is PaymentGateway ? _api as PaymentGateway : null;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => PaymentScreen(
          accessToken: widget.accessToken,
          appointmentId: payment.appointmentId,
          amountEtb: payment.amountEtb,
          referenceCode: payment.appointmentReference,
          api: gateway,
          bookingApi: widget.bookingApi,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings(context.watch<AppSettingsCubit>().state.language);
    final t = Theme.of(context).textTheme;
    final c = context.colors;

    final visual = _visualFor(s);
    final payment = _payment;
    final canRetryPayment =
        (_phase == _ResultPhase.failed || _phase == _ResultPhase.cancelled) &&
        payment != null &&
        payment.appointmentId.isNotEmpty &&
        payment.amountEtb > 0;

    return Scaffold(
      body: SafeArea(
        top: false,
        child: MediConnectTealPage(
          header: MediConnectTealHeader(
            centerTitle: true,
            title: s.pick(
              en: 'Payment result',
              am: 'የክፍያ ውጤት',
              om: 'Bu\'aa kaffaltii',
              ti: 'ውጽኢት ክፍሊት',
            ),
            onBack: _returnToAppointments,
          ),
          body: Center(
            child: SingleChildScrollView(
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
                      StitchCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            if (_phase == _ResultPhase.loading) ...[
                              const SizedBox(height: Space.s8),
                              const CircularProgressIndicator(),
                              const SizedBox(height: Space.s16),
                              Text(
                                s.pick(
                                  en: 'Verifying your payment with Chapa...',
                                  am: 'ክፍያዎን በChapa እያረጋገጥን ነው...',
                                  om: 'Kaffaltii keessan Chapa waliin mirkaneessaa jirra...',
                                  ti: 'ክፍሊትኩም ምስ Chapa ኣረጋግጽና ኣለና...',
                                ),
                                textAlign: TextAlign.center,
                                style: t.bodyLarge,
                              ),
                            ] else ...[
                              Icon(visual.$1, size: 56, color: visual.$2),
                              const SizedBox(height: Space.s12),
                              Text(
                                visual.$3,
                                textAlign: TextAlign.center,
                                style: t.titleLarge,
                              ),
                              const SizedBox(height: Space.s8),
                              Text(
                                visual.$4,
                                textAlign: TextAlign.center,
                                style: t.bodyMedium?.copyWith(color: c.text2),
                              ),
                              if (_phase == _ResultPhase.error &&
                                  _error != null) ...[
                                const SizedBox(height: Space.s8),
                                Text(
                                  _error!,
                                  textAlign: TextAlign.center,
                                  style: t.bodySmall?.copyWith(color: c.danger),
                                ),
                              ],
                            ],
                          ],
                        ),
                      ),
                      if (payment != null) ...[
                        const SizedBox(height: Space.s16),
                        StitchCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _ResultRow(
                                label: s.t('Transaction reference'),
                                value: payment.txRef ?? widget.txRef,
                              ),
                              if ((payment.appointmentReference ?? '').isNotEmpty ||
                                  payment.appointmentId.isNotEmpty) ...[
                                const SizedBox(height: Space.s8),
                                _ResultRow(
                                  label: s.t('Appointment reference'),
                                  value:
                                      (payment.appointmentReference ?? '')
                                              .isNotEmpty
                                          ? payment.appointmentReference!
                                          : payment.appointmentId,
                                ),
                              ],
                              const SizedBox(height: Space.s8),
                              _ResultRow(
                                label: s.t('Amount'),
                                value: _formatAmount(payment.amountEtb),
                              ),
                              if (_phase == _ResultPhase.success) ...[
                                const SizedBox(height: Space.s16),
                                Center(
                                  child: Container(
                                    padding: const EdgeInsets.all(Space.s12),
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: Radii.lg,
                                      border: Border.all(color: c.borderSubtle),
                                    ),
                                    child: QrImageView(
                                      data: _resolvedQrData,
                                      version: QrVersions.auto,
                                      size: 184,
                                      backgroundColor: Colors.white,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: Space.s12),
                              ],
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: Space.s20),
                      if (_phase == _ResultPhase.loading) ...[
                        OutlinedButton(
                          onPressed: _returnToAppointments,
                          child: Text(s.t('Return to appointment details')),
                        ),
                      ] else ...[
                        if (_phase == _ResultPhase.pending ||
                            _phase == _ResultPhase.error)
                          OutlinedButton(
                            onPressed: _verify,
                            child: Text(s.t('Check payment status')),
                          ),
                        if (canRetryPayment) ...[
                          OutlinedButton(
                            onPressed: _retryPayment,
                            child: Text(s.t('Retry payment')),
                          ),
                          const SizedBox(height: Space.s8),
                        ],
                        if (_phase != _ResultPhase.pending &&
                            _phase != _ResultPhase.error) ...[
                          if (canRetryPayment) const SizedBox(height: Space.s8),
                          FilledButton(
                            onPressed: _returnToAppointments,
                            child: Text(s.t('Return to appointment details')),
                          ),
                        ],
                      ],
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

  (IconData, Color, String, String) _visualFor(AppStrings s) {
    final c = context.colors;
    switch (_phase) {
      case _ResultPhase.success:
        return (
          Icons.check_circle_outline_rounded,
          c.success,
          s.pick(
            en: 'Payment successful',
            am: 'ክፍያው ተሳክቷል',
            om: 'Kaffaltiin milkaa\'eera',
            ti: 'ክፍሊት ተዓዊቱ ኣሎ',
          ),
          s.pick(
            en: 'Your payment is verified. Reception will still review and approve your appointment.',
            am: 'ክፍያዎ ተረጋግጧል። መቀበያ ክፍል አሁንም ቀጠሮዎን ይገመግማል።',
            om: 'Kaffaltiin keessan mirkanaa\'eera. Kutaan simannaa amma illee beellama keessan gamaaggama.',
            ti: 'ክፍሊትኩም ተረጋጊጹ ኣሎ። ክፍሊ ቅቡልነት ግን ቆጸራኹም ክግምግም እዩ።',
          ),
        );
      case _ResultPhase.pending:
        return (
          Icons.schedule_rounded,
          c.warning,
          s.pick(
            en: 'Payment pending',
            am: 'ክፍያ በመጠባበቅ ላይ',
            om: 'Kaffaltiin eegaa jira',
            ti: 'ክፍሊት ኣብ ምጽባይ ኣሎ',
          ),
          s.pick(
            en: 'Chapa has not confirmed this payment yet. Check again in a moment.',
            am: 'Chapa እስካሁን ክፍያውን አልቀበለውም። ከጥቂት ጊዜ በኋላ እንደገና ይመልከቱ።',
            om: 'Chapa hanga ammaatti kaffaltii kana hin mirkaneessine. Xiqqoo booda irra deebi\'aa ilaalaa.',
            ti: 'Chapa ክሳብ ሕጂ ነዚ ክፍሊት ኣይተቐበሎን። ድሕሪ ቁሩብ ግዜ ደጊምኩም ርኣዩ።',
          ),
        );
      case _ResultPhase.failed:
        return (
          Icons.error_outline_rounded,
          c.danger,
          s.pick(
            en: 'Payment failed',
            am: 'ክፍያው አልተሳካም',
            om: 'Kaffaltiin hin milkoofne',
            ti: 'ክፍሊት ኣይተዓወተን',
          ),
          s.pick(
            en: 'No payment was confirmed. You can try again.',
            am: 'ምንም ክፍያ አልተረጋገጠም። እንደገና መሞከር ይችላሉ።',
            om: 'Kaffaltiin hin mirkanaa\'ine. Irra deebi\'aa yaaluu dandeessu.',
            ti: 'ክፍሊት ኣይተረጋገጸን። ደጊምኩም ክትፍትኑ ትኽእሉ።',
          ),
        );
      case _ResultPhase.cancelled:
        return (
          Icons.cancel_outlined,
          c.danger,
          s.pick(
            en: 'Payment cancelled',
            am: 'ክፍያው ተሰርዟል',
            om: 'Kaffaltiin haqameera',
            ti: 'ክፍሊት ተሰሪዙ ኣሎ',
          ),
          s.pick(
            en: 'You stopped the checkout before payment. You can try again.',
            am: 'ከመክፈል በፊት ሂደቱን አቋርጠዋል። እንደገና መሞከር ይችላሉ።',
            om: 'Dura kaffaltii dhaabdanii jirtan. Irra deebi\'aa yaaluu dandeessu.',
            ti: 'ቅድሚ ምኽፋል ሂደቱ ኣቋሪጽኩም ኣለኹም። ደጊምኩም ክትፍትኑ ትኽእሉ።',
          ),
        );
      case _ResultPhase.invalid:
        return (
          Icons.link_off_rounded,
          c.danger,
          s.pick(
            en: 'Invalid payment link',
            am: 'የክፍያ አገናኝ ልክ አይደለም',
            om: 'Geessituun kaffaltii sirrii miti',
            ti: 'መላግቢ ክፍሊት ቅኑዕ ኣይኮነን',
          ),
          s.pick(
            en: 'This link cannot be used to verify a payment.',
            am: 'ይህ አገናኝ ክፍያን ለማረጋገጥ ሊያገለግል አይችልም።',
            om: 'Geessituun kun kaffaltii mirkaneessuuf hin oolu.',
            ti: 'እዚ መላግቢ ክፍሊት ንምርግጋጽ ኣይጥቀምን።',
          ),
        );
      case _ResultPhase.error:
        return (
          Icons.cloud_off_rounded,
          c.danger,
          s.pick(
            en: 'Could not verify payment',
            am: 'ክፍያውን ማረጋገጥ አልተቻለም',
            om: 'Kaffaltii mirkaneessuun hin danda\'amne',
            ti: 'ክፍሊት ምርግጋጽ ኣይተኻእለን',
          ),
          s.pick(
            en: 'Check your connection and try again.',
            am: 'ግንኙነትዎን ያረጋግጡ እና እንደገና ይሞክሩ።',
            om: 'Walqunnamtii keessan mirkaneeffadhaatii irra deebi\'aa yaalaa.',
            ti: 'ምትእስሳርኩም ኣረጋጊጽኩም ደጊምኩም ፈትኑ።',
          ),
        );
      case _ResultPhase.loading:
        return (
          Icons.hourglass_top_rounded,
          c.brand,
          s.t('Verifying payment'),
          '',
        );
    }
  }
}

class _ResultRow extends StatelessWidget {
  const _ResultRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = context.colors;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Text(
            label,
            style: t.bodyMedium?.copyWith(color: c.text2),
          ),
        ),
        const SizedBox(width: Space.s12),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: t.labelLarge?.copyWith(fontFeatures: AppType.tabular),
          ),
        ),
      ],
    );
  }
}
