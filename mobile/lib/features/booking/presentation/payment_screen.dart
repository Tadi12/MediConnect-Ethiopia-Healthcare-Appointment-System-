import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/services/payment_deep_link_service.dart';
import '../../../design/stitch_widgets.dart';
import '../../../design/tokens.dart';
import '../data/booking_api_client.dart';
import '../data/payment_api_client.dart';
import '../domain/booking_models.dart';
import 'payment_checkout_webview_screen.dart';

class PaymentScreen extends StatefulWidget {
  const PaymentScreen({
    super.key,
    required this.accessToken,
    required this.appointmentId,
    required this.amountEtb,
        this.referenceCode,
    this.api,
    this.bookingApi,
    this.openExternalUrl,
    this.openWebView,
    this.openCheckout,
    this.checkoutLauncher,
  });

  final String accessToken;
  final String appointmentId;
  final double amountEtb;
    final String? referenceCode;
  final PaymentGateway? api;
  final BookingGateway? bookingApi;
  final Future<bool> Function(Uri url)? openExternalUrl;
  final Future<bool> Function(Uri url)? openWebView;
  final Future<bool> Function(Uri url)? openCheckout;
  final Future<bool> Function(Uri url)? checkoutLauncher;

  @override
  State<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen>
    with WidgetsBindingObserver {
  String _provider = 'CHAPA';
  bool _paying = false;
  bool _checkingStatus = false;
  bool get _busy => _paying || _checkingStatus;
  bool _succeeded = false;
  bool _checkoutOpened = false;
  AppointmentItem? _appointment;
  String? _paymentId;
  String? _checkoutUrl;
  String? _error;

  PaymentGateway get _api => widget.api ?? PaymentApiClient();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // When the patient returns from the Chapa browser page, verify the
    // payment with the backend instead of trusting any local signal.
    if (state == AppLifecycleState.resumed &&
        _checkoutOpened &&
        !_succeeded &&
        !_busy &&
        _paymentId != null) {
      _checkStatus();
    }
  }

    Future<bool> _openUrl(Uri url) {
    final opener = widget.openExternalUrl ??
        widget.openWebView ??
        widget.openCheckout ??
        widget.checkoutLauncher;
    if (opener != null) return opener(url);
    // Use the in-app WebView only on platforms that support it.
    // Fall back to the system browser on desktop and web.
    if (Platform.isAndroid || Platform.isIOS) {
      return _openInAppWebView(url);
    }
    return _openExternalUrl(url);
  }

  Future<bool> _openExternalUrl(Uri url) async {
    try {
      return await launchUrl(url, mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }

  Future<bool> _openInAppWebView(Uri url) async {
    if (!mounted) return false;
    final result = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => PaymentCheckoutWebViewScreen(checkoutUrl: url.toString()),
      ),
    );
    return result ?? false;
  }

  String _formatAmount(double amount) {
    final value = amount == amount.roundToDouble()
        ? amount.toInt().toString()
        : amount.toStringAsFixed(2);
    return '$value ETB';
  }

    Future<void> _pay() async {
    if (_busy) return;
    setState(() {
      _paying = true;
      _error = null;
    });
    try {
      // Verify with the backend before reusing a checkout link. This avoids
      // reopening a Chapa checkout that has already completed.
      if (_paymentId != null && _checkoutUrl != null) {
        final status = await _checkStatus();
        if (!mounted) return;
        if (_succeeded) return;
        if (status == 'PENDING' || status == 'CREATED') {
          await _openCheckoutAndVerify(_checkoutUrl!);
          return;
        }
        if (status == null) {
          if (_error == null && mounted) {
            setState(
              () => _error =
                  'Could not verify payment status. Check your connection and try again.',
            );
          }
          return;
        }
        // FAILED, CANCELLED or EXPIRED: start a new payment attempt.
        _paymentId = null;
        _checkoutUrl = null;
        _error = null;
      }

      final payment = await _api.initiatePayment(
        accessToken: widget.accessToken,
        appointmentId: widget.appointmentId,
        provider: _provider,
      );
      if (!mounted) return;
      _paymentId = payment.paymentId;
      if (payment.isSucceeded) {
        // The backend verified an earlier checkout as already paid.
        PaymentResultSignal.notifyPaymentUpdated();
        setState(() => _succeeded = true);
        unawaited(_loadAppointment());
        return;
      }
      final checkoutUrl = payment.checkoutUrl;
      if (checkoutUrl == null || checkoutUrl.isEmpty) {
        setState(
          () => _error = 'The server did not return a Chapa checkout link. Try again.',
        );
        return;
      }
      _checkoutUrl = checkoutUrl;
      await _openCheckoutAndVerify(checkoutUrl);
    } catch (error) {
      if (!mounted) return;
      final message = error is Exception
          ? error.toString().replaceFirst('Exception: ', '').trim()
          : error.toString().trim();
      setState(
        () => _error = message.isNotEmpty
            ? message
            : 'Payment could not be started. Check your connection and try again.',
      );
    } finally {
      if (mounted) setState(() => _paying = false);
    }
  }

  Future<void> _checkPaymentStatus() async {
    if (_busy) return;
    setState(() {
      _checkingStatus = true;
      _error = null;
    });
    try {
      await _checkStatus();
    } finally {
      if (mounted) setState(() => _checkingStatus = false);
    }
  }

  Future<void> _openCheckoutAndVerify(String checkoutUrl) async {
    final opened = await _openUrl(Uri.parse(checkoutUrl));
    if (!mounted) return;
    setState(() {
      _checkoutOpened = true;
      if (!opened && _error == null) {
        _error = 'Checkout closed. Check your payment status.';
      }
    });
    await _verifyAfterCheckout();
  }

  Future<void> _verifyAfterCheckout() async {
    // Chapa can take a moment to report the final status. Retry only while the
    // backend reports the payment as pending.
    for (var attempt = 0; attempt < 4; attempt++) {
      final status = await _checkStatus();
      if (!mounted || _succeeded) return;
      if (status != 'PENDING' && status != 'CREATED') return;
      if (attempt < 3) {
        await Future<void>.delayed(const Duration(milliseconds: 1000));
      }
    }
  }

  Future<String?> _checkStatus() async {
    try {
      final payment = _paymentId != null && _paymentId!.isNotEmpty
          ? await _api.verifyPayment(
              accessToken: widget.accessToken,
              paymentId: _paymentId!,
            )
          : await _api.getPaymentStatus(
              accessToken: widget.accessToken,
              appointmentId: widget.appointmentId,
            );
      if (!mounted) return null;
      if (payment == null) return null;
      final status = payment.status.toUpperCase();
      if (payment.isSucceeded) {
        PaymentResultSignal.notifyPaymentUpdated();
        setState(() => _succeeded = true);
        unawaited(_loadAppointment());
        // Keep the success screen visible; the user dismisses it with
        // the Close button, which returns to My Appointments.
        return status;
      }
      if (status == 'FAILED') {
        setState(() => _error = 'Payment failed. You can try again.');
      } else if (status == 'CANCELLED') {
        setState(() => _error = 'Payment was cancelled. You can try again.');
      } else if (status == 'EXPIRED') {
        setState(
          () => _error = 'Payment expired. Try again to start a new payment.',
        );
      }
      return status;
    } catch (_) {
      if (mounted) {
        setState(
          () => _error =
              'Could not verify payment status. Check your connection and try again.',
        );
      }
      return null;
    }
  }

  Future<void> _loadAppointment() async {
    final api = widget.bookingApi;
    if (api == null) return;
    try {
      final items = await api.getMyAppointments(accessToken: widget.accessToken);
      final matches = items
          .where((item) => item.appointmentId == widget.appointmentId)
          .toList();
      if (matches.isNotEmpty && mounted) {
        setState(() => _appointment = matches.first);
      }
    } catch (_) {
      // Best-effort: the reference code still provides a fallback QR.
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
    if (widget.referenceCode != null && widget.referenceCode!.isNotEmpty) {
      return widget.referenceCode!;
    }
    return widget.appointmentId;
  }

  String get _referenceLabel {
    final appointment = _appointment;
    if (appointment?.referenceCode != null &&
        appointment!.referenceCode.isNotEmpty) {
      return appointment.referenceCode;
    }
    if (widget.referenceCode != null && widget.referenceCode!.isNotEmpty) {
      return widget.referenceCode!;
    }
    return widget.appointmentId;
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings(context.watch<AppSettingsCubit>().state.language);
    final t = Theme.of(context).textTheme;
    final c = context.colors;

    return Scaffold(
      body: SafeArea(
        top: false,
        child: MediConnectTealPage(
          header: MediConnectTealHeader(
            centerTitle: true,
            title: s.pick(
              en: 'Consultation deposit',
              am: 'የማማከር ክፍያ',
              om: 'Kaffaltii marii duraa',
              ti: 'መቐደም ክፍሊት ምኽሪ',
            ),
            onBack: () => Navigator.of(context).maybePop(),
          ),
          onRefresh: _loadAppointment,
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
            if (!_succeeded) ...[
            StitchCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    s.pick(
                      en: 'Deposit amount',
                      am: 'የክፍያ መጠን',
                      om: 'Hamma kaffaltii',
                      ti: 'መጠን ክፍሊት',
                    ),
                    style: t.bodyMedium?.copyWith(color: c.text2),
                  ),
                  const SizedBox(height: Space.s4),
                  Text(
                    _formatAmount(widget.amountEtb),
                    style: t.headlineSmall?.copyWith(
                      fontFeatures: AppType.tabular,
                    ),
                  ),
                  if (widget.referenceCode != null &&
                      widget.referenceCode!.isNotEmpty) ...[
                    const SizedBox(height: Space.s8),
                    Text(
                      '${s.t('Reference')}: ${widget.referenceCode}',
                      style: t.bodyMedium?.copyWith(color: c.text2),
                    ),
                  ],
                  const SizedBox(height: Space.s12),
                  Text(
                    s.pick(
                      en: 'Pay this deposit to hold your appointment request. Reception will review and approve your appointment after payment.',
                      am: 'ይህን የቅድመ ክፍያ ይክፈሉ። ክፍያው ከደረሰ በኋላ ዶክተሩ ቀጠሮዎን ማረጋገጥ ይችላሉ።',
                      om: 'Gaaffii beellama keessan qabachuuf kaffaltii duraa kana kaffalaa. Erga kaffaltiin gahee booda doktorri mirkaneessuu danda\'a.',
                      ti: 'ሕቶ ቆጸራኹም ንምሓዝ ነዚ መቐደም ክፍሊት ክፈሉ። ክፍሊት ምስ በጽሐ ሓኪም ከረጋግጾ ይኽእል እዩ።',
                    ),
                    style: t.bodyMedium?.copyWith(color: c.text2),
                  ),
                ],
              ),
            ),
            const SizedBox(height: Space.s16),
            ],
            if (_succeeded) ...[
              _StatusLine(
                icon: Icons.check_circle_outlined,
                color: c.success,
                title: s.pick(
                  en: 'Payment successful',
                  am: 'ክፍያው ተሳክቷል',
                  om: 'Kaffaltiin milkaa\'e',
                  ti: 'ክፍሊት ተዓዊቱ',
                ),
                message: s.pick(
                  en: 'Your payment is verified. Your appointment QR code and reference are ready.',
                  am: 'ክፍያዎ ተረጋግጧል። የቆጸራዎ ኪውአር ኮድ እና ማጣቀሻ ዝግጁ ናቸው።',
                  om: 'Kaffaltiin keessan mirkanaa\'eera. Koodii QR fi referansii beellama keessan qophaa\'a.',
                  ti: 'ክፍሊትኩም ተረጋጊጹ ኣሎ። ኪውአር ኮድን ማጣቀሻን ቆጸራኹም ዝግጁ እዩ።',
                ),
              ),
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
              Text(
                s.t('Reference'),
                style: t.labelSmall?.copyWith(color: c.text2),
              ),
              const SizedBox(height: Space.s4),
              StitchMonoBadge(text: _referenceLabel),
              const SizedBox(height: Space.s16),
              FilledButton(
                onPressed: () => Navigator.of(context).pop(true),
                child: Text(s.t('Close')),
              ),
            ] else ...[
              Text(
                s.pick(
                  en: 'Choose a payment method',
                  am: 'የክፍያ መንገድን ይምረጡ',
                  om: 'Mala kaffaltii filadhaa',
                  ti: 'መንገዲ ክፍሊት ምረጹ',
                ),
                style: t.titleSmall,
              ),
              const SizedBox(height: Space.s12),
              _ProviderOption(
                label: 'Chapa',
                logoAsset: 'assets/images/chapa_logo.png',
                selected: _provider == 'CHAPA',
                onTap: _busy
                    ? null
                    : () => setState(() => _provider = 'CHAPA'),
              ),
              if (_error != null) ...[
                const SizedBox(height: Space.s16),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.error_outline, size: 20, color: c.danger),
                    const SizedBox(width: Space.s8),
                    Expanded(
                      child: Text(
                        s.lang == AppLanguage.en
                            ? _error!
                            : s.pick(
                                en: _error!,
                                am: 'ክፍያውን መጀመር አልተቻለም። ግንኙነቱን ያረጋግጡ እና እንደገና ይሞክሩ።',
                                om: 'Kaffaltii jalqabuun hin danda\'amne. Walqunnamtii mirkaneeffadhaatii irra deebi\'aa yaalaa.',
                                ti: 'ክፍሊት ምጅማር ኣይተኻእለን። ምትእስሳር ኣረጋጊጽኩም ደጊምኩም ፈትኑ።',
                              ),
                        style: t.bodySmall?.copyWith(color: c.danger),
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: Space.s24),
              FilledButton(
                onPressed: _busy ? null : _pay,
                child: _paying
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(
                        s.pick(
                          en: 'Pay now',
                          am: 'ክፍያ ይክፈሉ',
                          om: 'Kaffaltii kaffalaa',
                          ti: 'መቐደም ክፈሉ',
                        ),
                      ),
              ),
              if (_checkoutOpened) ...[
                const SizedBox(height: Space.s12),
                Text(
                  s.pick(
                    en: 'Complete the payment in the provider app or browser, then return here.',
                    am: 'በአቅራቢው መተግበሪያ ወይም አሳሽ ውስጥ ክፍያውን ያጠናቅቁ እና ወደዚህ ይመልሱ።',
                    om: 'Appii ykn biraawuzarii dhiyeessaa keessatti kaffaltii xumuraatii asitti deebi\'aa.',
                    ti: 'ኣብ መተግበሪ ወይ መርበብ ወሃቢ ክፍሊት ዛዚምኩም ናብዚ ተመለሱ።',
                  ),
                  style: t.bodySmall?.copyWith(color: c.text2),
                ),
                const SizedBox(height: Space.s12),
                OutlinedButton(
                  onPressed: _busy ? null : _checkPaymentStatus,
                  child: _checkingStatus
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(
                          s.pick(
                            en: 'Check payment status',
                            am: 'የክፍያ ሁኔታን ይመልከቱ',
                            om: 'Haala kaffaltii ilaali',
                            ti: 'ኩነታት ክፍሊት ርኣዩ',
                          ),
                        ),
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
    );
  }
}

class _ProviderOption extends StatelessWidget {
  const _ProviderOption({
    required this.label,
    required this.selected,
    required this.onTap,
    this.logoAsset,
  });

  final String label;
  final String? logoAsset;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = context.colors;
    return Semantics(
      selected: selected,
      button: true,
      label: label,
      child: StitchCard(
        onTap: onTap,
        borderColor: selected ? c.brand : c.borderSubtle,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Row(
            children: [
              if (logoAsset != null) ...[
                Image.asset(
                  logoAsset!,
                  height: 24,
                  fit: BoxFit.contain,
                  semanticLabel: label,
                ),
                const SizedBox(width: Space.s8),
              ],
              Expanded(
                child: Text(
                  'pay with chapa',
                  textAlign: TextAlign.end,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: t.bodyMedium,
                ),
              ),
              const SizedBox(width: Space.s12),
              const SizedBox(width: Space.s8),
              Icon(
                selected ? Icons.check_circle_outlined : Icons.circle_outlined,
                size: 20,
                color: selected ? c.brand : c.text3,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatusLine extends StatelessWidget {
  const _StatusLine({
    required this.icon,
    required this.color,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = context.colors;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20, color: color),
        const SizedBox(width: Space.s12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: t.titleSmall),
              const SizedBox(height: Space.s4),
              Text(message, style: t.bodyMedium?.copyWith(color: c.text2)),
            ],
          ),
        ),
      ],
    );
  }
}
