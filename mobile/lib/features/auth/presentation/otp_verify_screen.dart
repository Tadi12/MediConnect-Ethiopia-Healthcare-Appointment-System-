import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../design/mediconnect_logo.dart';
import '../../../design/tokens.dart';
import 'auth_bloc.dart';
import 'widgets/auth_feedback_banner.dart';

class OtpVerifyScreen extends StatefulWidget {
  const OtpVerifyScreen({
    super.key,
    required this.email,
    this.feedback,
  });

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
    context.read<AuthBloc>().add(AuthVerifyOtpRequested(
          email: widget.email,
          otpCode: _otpController.text.trim(),
        ));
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
      appBar: AppBar(
        title: Row(
          children: [
            const MediConnectLogo(size: 24),
            const SizedBox(width: Space.s8),
            Expanded(child: Text(s.verifyEmailTitle)),
          ],
        ),
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final edge = constraints.maxWidth >= 600 ? Space.s24 : Space.s16;
            return SingleChildScrollView(
              padding: EdgeInsets.all(edge),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: (constraints.maxHeight - edge * 2)
                      .clamp(0.0, double.infinity),
                ),
                child: Form(
                  key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        LinearProgressIndicator(
                          value: 1.0,
                          backgroundColor: c.surface2,
                          color: c.brand,
                        ),
                        const SizedBox(height: Space.s8),
                        Text(
                          s.isAm ? 'ደረጃ 2 ከ 2' : 'Step 2 of 2',
                          style: t.labelSmall?.copyWith(color: c.text3),
                          textAlign: TextAlign.end,
                        ),
                        const SizedBox(height: Space.s24),
                        Center(
                          child: Container(
                            padding: const EdgeInsets.all(Space.s16),
                            decoration: BoxDecoration(
                              color: c.surface1,
                              borderRadius: Radii.lg,
                              border: Border.all(color: c.borderSubtle),
                            ),
                            child: Icon(
                              Icons.mark_email_read_outlined,
                              size: 32,
                              color: c.brand,
                            ),
                          ),
                        ),
                        const SizedBox(height: Space.s20),
                        Text(
                          s.verifyEmailTitle,
                          style: t.headlineSmall,
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: Space.s8),
                        Text(
                          s.otpSentHint,
                          style: t.bodyMedium?.copyWith(color: c.text2),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: Space.s4),
                        Text(
                          widget.email,
                          style: t.titleSmall,
                          textAlign: TextAlign.center,
                        ),
                        AnimatedSwitcher(
                          duration: AppMotion.fast,
                          switchInCurve: AppMotion.ease,
                          switchOutCurve: AppMotion.ease,
                          child: widget.feedback != null
                              ? Padding(
                                  key: ValueKey(widget.feedback),
                                  padding:
                                      const EdgeInsets.only(top: Space.s16),
                                  child: AuthFeedbackBanner(
                                      message: widget.feedback!),
                                )
                              : const SizedBox.shrink(),
                        ),
                        const SizedBox(height: Space.s24),
                        GestureDetector(
                          onTap: () => _focusNode.requestFocus(),
                          child: LayoutBuilder(
                            builder: (context, boxConstraints) {
                              final gap = Space.s8;
                              final cellWidth =
                                  ((boxConstraints.maxWidth - gap * 5) / 6)
                                      .clamp(38.0, 56.0);
                              return Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: List.generate(6, (index) {
                                  final char = index < code.length
                                      ? code[index]
                                      : '';
                                  final isCurrent = index == code.length &&
                                      _focusNode.hasFocus;
                                  return Padding(
                                    padding: EdgeInsets.only(
                                      right: index < 5 ? gap : 0,
                                    ),
                                    child: AnimatedContainer(
                                      duration: AppMotion.fast,
                                      curve: AppMotion.ease,
                                      width: cellWidth,
                                      padding: const EdgeInsets.symmetric(
                                        vertical: Space.s12,
                                      ),
                                      decoration: BoxDecoration(
                                        color: c.surface1,
                                        borderRadius: Radii.md,
                                        border: Border.all(
                                          color: isCurrent || char.isNotEmpty
                                              ? c.brand
                                              : c.borderSubtle,
                                          width: isCurrent ? 2 : 1,
                                        ),
                                      ),
                                      child: Text(
                                        char.isEmpty ? '·' : char,
                                        textAlign: TextAlign.center,
                                        style: t.titleLarge?.copyWith(
                                          fontFeatures: AppType.tabular,
                                          color: char.isEmpty
                                              ? c.text3
                                              : c.text1,
                                        ),
                                      ),
                                    ),
                                  );
                                }),
                              );
                            },
                          ),
                        ),
                        const SizedBox(height: Space.s12),
                        TextFormField(
                          controller: _otpController,
                          focusNode: _focusNode,
                          keyboardType: TextInputType.number,
                          maxLength: 6,
                          onChanged: (_) => setState(() {}),
                          decoration: InputDecoration(
                            labelText: s.otpCodeLabel,
                            prefixIcon: const Icon(Icons.pin_outlined),
                          ),
                          validator: (v) => (v == null || v.trim().length != 6)
                              ? 'Enter the 6-digit code.'
                              : null,
                        ),
                        const SizedBox(height: Space.s8),
                        Wrap(
                          alignment: WrapAlignment.center,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: Space.s8,
                          children: [
                            Text(
                              _secondsRemaining > 0
                                  ? (s.isAm
                                      ? 'ኮዱ የሚያበቃው በ ${_formatCountdown(_secondsRemaining)}'
                                      : 'Code expires in ${_formatCountdown(_secondsRemaining)}')
                                  : (s.isAm
                                      ? 'አዲስ ኮድ መላክ ይችላሉ'
                                      : 'You can request a new code'),
                              style: t.bodySmall?.copyWith(
                                color: c.text2,
                                fontFeatures: AppType.tabular,
                              ),
                            ),
                            TextButton(
                              onPressed: isLoading ? null : _resend,
                              child: Text(s.resendOtp),
                            ),
                          ],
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
                ),
              );
          },
        ),
      ),
    );
  }
}
