import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../design/mediconnect_logo.dart';
import '../../../design/stitch_widgets.dart';
import '../../../design/tokens.dart';
import 'auth_bloc.dart';
import 'widgets/auth_feedback_banner.dart';

class OtpVerifyScreen extends StatefulWidget {
  const OtpVerifyScreen({super.key, required this.email, this.feedback});

  final String email;
  final String? feedback;

  @override
  State<OtpVerifyScreen> createState() => _OtpVerifyScreenState();
}

class _OtpVerifyScreenState extends State<OtpVerifyScreen> {
  final _formKey = GlobalKey<FormState>();
  final _otpController = TextEditingController();
  final _focusNode = FocusNode();
  int _secondsRemaining = 60;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _startCountdown();
  }

  void _startCountdown() {
    _timer?.cancel();
    setState(() => _secondsRemaining = 60);
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_secondsRemaining <= 1) {
        timer.cancel();
        setState(() => _secondsRemaining = 0);
      } else {
        setState(() => _secondsRemaining -= 1);
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _otpController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    context.read<AuthBloc>().add(
      AuthVerifyOtpRequested(
        email: widget.email,
        otpCode: _otpController.text.trim(),
      ),
    );
  }

  void _resend() {
    _startCountdown();
    context.read<AuthBloc>().add(AuthResendOtpRequested(email: widget.email));
  }

  String _formatCountdown(int seconds) {
    final m = (seconds ~/ 60).toString().padLeft(2, '0');
    final s = (seconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<AppSettingsCubit>().state;
    final s = AppStrings(settings.language);
    final t = Theme.of(context).textTheme;
    final c = context.colors;
    final isLoading = context.watch<AuthBloc>().state is AuthLoading;
    final code = _otpController.text;

    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final edge = constraints.maxWidth >= 600 ? Space.s24 : Space.s16;
            return SingleChildScrollView(
              padding: EdgeInsets.symmetric(
                horizontal: edge,
                vertical: Space.s20,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: 448,
                    minHeight: (constraints.maxHeight - Space.s40).clamp(
                      0.0,
                      double.infinity,
                    ),
                  ),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Top bar matching Stitch otp_verification
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Row(
                                children: [
                                  const MediConnectLogo(
                                    size: 24,
                                    borderRadius: Radii.full,
                                  ),
                                  const SizedBox(width: Space.s8),
                                  Flexible(
                                    child: Text(
                                      'MediConnect',
                                      style: t.titleSmall,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const MediConnectThemeToggle(),
                          ],
                        ),
                        const SizedBox(height: Space.s24),

                        Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Center(
                              child: Container(
                                width: 56,
                                height: 56,
                                decoration: BoxDecoration(
                                  color: c.primaryContainer,
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  Icons.mail_outline_rounded,
                                  size: 28,
                                  color: c.brand,
                                ),
                              ),
                            ),
                            const SizedBox(height: Space.s16),
                            Text(
                              s.verifyEmailTitle,
                              style: t.headlineSmall,
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: Space.s8),
                            Text(
                              allowBreaks(
                                s.isAm
                                    ? 'ወደ ${widget.email} የተላከውን ባለ 6-አሃዝ ኮድ ያስገቡ።'
                                    : 'Enter the 6-digit verification code sent via Email to ${widget.email}.',
                              ),
                              style: t.bodyMedium?.copyWith(color: c.text2),
                              textAlign: TextAlign.center,
                            ),
                            AnimatedSwitcher(
                              duration: AppMotion.fast,
                              switchInCurve: AppMotion.ease,
                              switchOutCurve: AppMotion.ease,
                              child: widget.feedback != null
                                  ? Padding(
                                      key: ValueKey(widget.feedback),
                                      padding: const EdgeInsets.only(
                                        top: Space.s16,
                                      ),
                                      child: AuthFeedbackBanner(
                                        message: widget.feedback!,
                                      ),
                                    )
                                  : const SizedBox.shrink(),
                            ),
                            const SizedBox(height: Space.s20),

                            StitchCard(
                              padding: const EdgeInsets.all(Space.s20),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Text(
                                    s.isAm
                                        ? 'ባለ 6-አሃዝ የማረጋገጫ ኮድ'
                                        : '6-digit verification code',
                                    style: t.labelMedium,
                                  ),
                                  const SizedBox(height: Space.s12),
                                  GestureDetector(
                                    onTap: () => _focusNode.requestFocus(),
                                    child: LayoutBuilder(
                                      builder: (context, boxConstraints) {
                                        final gap =
                                            boxConstraints.maxWidth < 280
                                            ? Space.s4
                                            : Space.s8;
                                        return Row(
                                          children: [
                                            for (var i = 0; i < 6; i++) ...[
                                              if (i > 0) SizedBox(width: gap),
                                              Expanded(
                                                child: AnimatedContainer(
                                                  duration: AppMotion.fast,
                                                  curve: AppMotion.ease,
                                                  height: 52,
                                                  alignment: Alignment.center,
                                                  decoration: BoxDecoration(
                                                    color: c.surface1,
                                                    borderRadius: Radii.md,
                                                    border: Border.all(
                                                      color:
                                                          (i == code.length ||
                                                                  (i == 5 &&
                                                                      code.length ==
                                                                          6)) ||
                                                              (i < code.length)
                                                          ? c.brand
                                                          : c.borderSubtle,
                                                      width:
                                                          (i == code.length ||
                                                              (i == 5 &&
                                                                  code.length ==
                                                                      6))
                                                          ? 2
                                                          : 1,
                                                    ),
                                                  ),
                                                  child: Text(
                                                    i < code.length
                                                        ? code[i]
                                                        : '•',
                                                    style: AppType.mono(
                                                      context,
                                                      color: i >= code.length
                                                          ? c.text3
                                                          : c.text1,
                                                    ).copyWith(fontSize: 18),
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ],
                                        );
                                      },
                                    ),
                                  ),
                                  // Hidden input driving the 6 boxes
                                  SizedBox(
                                    height: 1,
                                    child: Opacity(
                                      opacity: 0,
                                      child: TextFormField(
                                        controller: _otpController,
                                        focusNode: _focusNode,
                                        autofocus: true,
                                        keyboardType: TextInputType.number,
                                        maxLength: 6,
                                        onChanged: (v) {
                                          setState(() {});
                                          if (v.trim().length == 6 &&
                                              !isLoading) {
                                            _submit();
                                          }
                                        },
                                        validator: (v) =>
                                            (v == null || v.trim().length != 6)
                                            ? 'Enter the 6-digit code.'
                                            : null,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: Space.s16),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: Space.s12,
                                      vertical: Space.s8,
                                    ),
                                    decoration: BoxDecoration(
                                      color: c.bg,
                                      borderRadius: Radii.md,
                                    ),
                                    child: Wrap(
                                      alignment: WrapAlignment.spaceBetween,
                                      crossAxisAlignment:
                                          WrapCrossAlignment.center,
                                      spacing: Space.s8,
                                      runSpacing: Space.s4,
                                      children: [
                                        Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              Icons.schedule_rounded,
                                              size: 18,
                                              color: c.brand,
                                            ),
                                            const SizedBox(width: Space.s8),
                                            Flexible(
                                              child: Text(
                                                s.isAm
                                                    ? 'ጊዜው ያልቃል ${_formatCountdown(_secondsRemaining)}'
                                                    : 'Expires in ${_formatCountdown(_secondsRemaining)}',
                                                style: t.bodySmall?.copyWith(
                                                  color: c.text2,
                                                  fontFeatures: AppType.tabular,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                        TextButton(
                                          onPressed:
                                              (isLoading ||
                                                  _secondsRemaining > 0)
                                              ? null
                                              : _resend,
                                          style: TextButton.styleFrom(
                                            minimumSize: const Size(44, 36),
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: Space.s8,
                                            ),
                                          ),
                                          child: Text(s.resendOtp),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: Space.s20),
                                  FilledButton(
                                    onPressed: isLoading ? null : _submit,
                                    child: isLoading
                                        ? SizedBox(
                                            width: 20,
                                            height: 20,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: c.onBrand,
                                            ),
                                          )
                                        : Text(s.verifyButton),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: Space.s24),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
