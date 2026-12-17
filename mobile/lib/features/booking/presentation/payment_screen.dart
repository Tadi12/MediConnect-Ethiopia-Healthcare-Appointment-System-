import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../design/stitch_widgets.dart';
import '../../../design/tokens.dart';
import '../data/payment_api_client.dart';

class PaymentScreen extends StatefulWidget {
  const PaymentScreen({
    super.key,
    required this.accessToken,
    required this.appointmentId,
    required this.amountEtb,
    this.referenceCode,
    this.api,
    this.openExternalUrl,
  });

  final String accessToken;
  final String appointmentId;
  final double amountEtb;
  final String? referenceCode;
  final PaymentGateway? api;
  final Future<bool> Function(Uri url)? openExternalUrl;

  @override
  State<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen> {
  String _provider = 'TELEBIRR';
  bool _busy = false;
  bool _succeeded = false;
  bool _checkoutOpened = false;
  String? _error;

  PaymentGateway get _api => widget.api ?? PaymentApiClient();

  Future<bool> _openUrl(Uri url) {
    if (widget.openExternalUrl != null) return widget.openExternalUrl!(url);
    return launchUrl(url, mode: LaunchMode.externalApplication);
  }

  String _formatAmount(double amount) {
    final value = amount == amount.roundToDouble()
        ? amount.toInt().toString()
        : amount.toStringAsFixed(2);
    return '$value ETB';
  }

  Future<void> _pay() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final payment = await _api.initiatePayment(
        accessToken: widget.accessToken,
        appointmentId: widget.appointmentId,
        provider: _provider,
      );
      if (!mounted) return;
      final checkoutUrl = payment.checkoutUrl;
      if (checkoutUrl != null && checkoutUrl.isNotEmpty) {
        await _openUrl(Uri.parse(checkoutUrl));
        if (!mounted) return;
        setState(() => _checkoutOpened = true);
        await _checkStatus();
      } else {
        setState(() => _checkoutOpened = true);
      }
    } catch (_) {
      if (!mounted) return;
      setState(
        () => _error = 'Payment could not be started. Check your connection and try again.',
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _checkStatus() async {
    try {
      final payment = await _api.getPaymentStatus(
        accessToken: widget.accessToken,
        appointmentId: widget.appointmentId,
      );
      if (!mounted) return;
      if (payment != null && payment.isSucceeded) {
        setState(() => _succeeded = true);
      }
    } catch (_) {
      // Status will be retried from the check button.
    }
  }

  @override
  Widget build(BuildContext context) {
    final isAm =
        context.watch<AppSettingsCubit>().state.language == AppLanguage.am;
    final t = Theme.of(context).textTheme;
    final c = context.colors;

    return Scaffold(
      body: SafeArea(
        top: false,
        child: MediConnectTealPage(
          header: MediConnectTealHeader(
            centerTitle: true,
            title: isAm ? 'የማማከር ክፍያ' : 'Consultation deposit',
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
                  Space.s32,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
            StitchCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isAm ? 'የክፍያ መጠን' : 'Deposit amount',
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
                      '${isAm ? 'የማጣቀሻ ቁጥር' : 'Reference'}: ${widget.referenceCode}',
                      style: t.bodyMedium?.copyWith(color: c.text2),
                    ),
                  ],
                  const SizedBox(height: Space.s12),
                  Text(
                    isAm
                        ? 'ይህን የቅድመ ክፍያ ይክፈሉ። ክፍያው ከደረሰ በኋላ ዶክተሩ ቀጠሮዎን ማረጋገጥ ይችላሉ።'
                        : 'Pay this deposit to hold your appointment request. The doctor can confirm it once payment is received.',
                    style: t.bodyMedium?.copyWith(color: c.text2),
                  ),
                ],
              ),
            ),
            const SizedBox(height: Space.s16),
            if (_succeeded) ...[
              _StatusLine(
                icon: Icons.check_circle_outlined,
                color: c.success,
                title: isAm ? 'ክፍያው ተቀብሧል' : 'Payment received',
                message: isAm
                    ? 'ዶክተሩ አሁን ቀጠሮዎን ማረጋገጥ ይችላሉ።'
                    : 'The doctor can now confirm your appointment.',
              ),
              const SizedBox(height: Space.s16),
              FilledButton(
                onPressed: () => Navigator.of(context).pop(true),
                child: Text(isAm ? 'እሺ' : 'Done'),
              ),
            ] else ...[
              Text(
                isAm ? 'የክፍያ መንገድን ይምረጡ' : 'Choose a payment method',
                style: t.titleSmall,
              ),
              const SizedBox(height: Space.s12),
              _ProviderOption(
                label: 'Telebirr',
                selected: _provider == 'TELEBIRR',
                onTap: _busy
                    ? null
                    : () => setState(() => _provider = 'TELEBIRR'),
              ),
              const SizedBox(height: Space.s8),
              _ProviderOption(
                label: 'CBE Birr',
                selected: _provider == 'CBE_BIRR',
                onTap: _busy
                    ? null
                    : () => setState(() => _provider = 'CBE_BIRR'),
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
                        isAm
                            ? 'ክፍያውን መጀመር አልተቻለም። ግንኙነቱን ያረጋግጡ እና እንደገና ይሞክሩ።'
                            : _error!,
                        style: t.bodySmall?.copyWith(color: c.danger),
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: Space.s24),
              FilledButton(
                onPressed: _busy ? null : _pay,
                child: _busy
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(isAm ? 'ክፍያ ይክፈሉ' : 'Pay deposit'),
              ),
              if (_checkoutOpened) ...[
                const SizedBox(height: Space.s12),
                Text(
                  isAm ? 'በአቅራቢው መተግበሪያ ወይም አሳሽ ውስጥ ክፍያውን ያጠናቅቁ እና ወደዚህ ይመልሱ።' : 'Complete the payment in the provider app or browser, then return here.',
                  style: t.bodySmall?.copyWith(color: c.text2),
                ),
                const SizedBox(height: Space.s12),
                OutlinedButton(
                  onPressed: _busy ? null : _checkStatus,
                  child: Text(
                    isAm ? 'የክፍያ ሁኔታን ይመልከቱ' : 'Check payment status',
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
  });

  final String label;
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
              Expanded(child: Text(label, style: t.bodyLarge)),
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
