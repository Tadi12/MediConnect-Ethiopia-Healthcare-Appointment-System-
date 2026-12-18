import 'dart:async';

import 'package:flutter/services.dart';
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
  final List<TextEditingController> _digitControllers = List.generate(
    6,
    (_) => TextEditingController(),
  );
  final List<FocusNode> _digitFocusNodes = List.generate(
    6,
    (_) => FocusNode(),
  );
  final List<FocusNode> _keyListenerFocusNodes = List.generate(
    6,
    (_) => FocusNode(skipTraversal: true),
  );
  int _secondsRemaining = 60;
  Timer? _timer;
  String? _otpError;

  String get _otpCode => _digitControllers.map((c) => c.text).join();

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
    for (final c in _digitControllers) {
      c.dispose();
    }
    for (final f in _digitFocusNodes) {
      f.dispose();
    }
    for (final f in _keyListenerFocusNodes) {
      f.dispose();
    }
    super.dispose();
  }

  void _handleDigitChanged(int index, String raw, bool isLoading) {
    final digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length > 1) {
      final start = digits.length >= 6 ? 0 : index;
      for (var offset = 0; offset < digits.length && start + offset < 6; offset++) {
        _digitControllers[start + offset].text = digits[offset];
      }
      final nextIndex = (start + digits.length).clamp(0, 5);
      _digitFocusNodes[nextIndex].requestFocus();
    } else if (digits.length == 1) {
      if (_digitControllers[index].text != digits) {
        _digitControllers[index].text = digits;
        _digitControllers[index].selection = const TextSelection.collapsed(
          offset: 1,
        );
      }
      if (index < 5) {
        _digitFocusNodes[index + 1].requestFocus();
      } else {
        _digitFocusNodes[index].unfocus();
      }
    } else {
      if (index > 0) {
        _digitFocusNodes[index - 1].requestFocus();
      }
    }
    setState(() => _otpError = null);
    if (_otpCode.length == 6 && !isLoading) {
      _submit();
    }
  }

  void _submit() {
    final code = _otpCode.trim();
    if (code.length != 6) {
      setState(() => _otpError = 'Enter the 6-digit code.');
      return;
    }
    setState(() => _otpError = null);
    context.read<AuthBloc>().add(
      AuthVerifyOtpRequested(
        email: widget.email,
        otpCode: code,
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
                                s.pick(
                                  en: 'Enter the 6-digit verification code sent via Email to ${widget.email}.',
                                  am: 'ወደ ${widget.email} የተላከውን ባለ 6-አሃዝ ኮድ ያስገቡ።',
                                  om: 'Koodii mirkaneessaa dijiitii 6 gara ${widget.email} ergame galchaa.',
                                  ti: 'ናብ ${widget.email} ዝተላእከ 6-ዲጂት ናይ መረጋገጺ ኮድ ኣእትዉ።',
                                ),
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
                                    s.otpCodeLabel,
                                    style: t.labelMedium,
                                  ),
                                  const SizedBox(height: Space.s12),
                                  LayoutBuilder(
                                    builder: (context, boxConstraints) {
                                      final gap = boxConstraints.maxWidth < 280
                                          ? Space.s4
                                          : Space.s8;
                                      return Row(
                                        children: [
                                          for (var i = 0; i < 6; i++) ...[
                                            if (i > 0) SizedBox(width: gap),
                                            Expanded(
                                              child: SizedBox(
                                                height: 54,
                                                child: KeyboardListener(
                                                  focusNode:
                                                      _keyListenerFocusNodes[i],
                                                  onKeyEvent: (event) {
                                                    if (event is KeyDownEvent &&
                                                        event.logicalKey ==
                                                            LogicalKeyboardKey
                                                                .backspace &&
                                                        _digitControllers[i]
                                                            .text
                                                            .isEmpty &&
                                                        i > 0) {
                                                      _digitControllers[i - 1]
                                                          .clear();
                                                      _digitFocusNodes[i - 1]
                                                          .requestFocus();
                                                      setState(
                                                        () => _otpError = null,
                                                      );
                                                    }
                                                  },
                                                  child: TextField(
                                                    controller:
                                                        _digitControllers[i],
                                                    focusNode:
                                                        _digitFocusNodes[i],
                                                    autofocus: i == 0,
                                                    enabled: !isLoading,
                                                    textAlign: TextAlign.center,
                                                    keyboardType:
                                                        TextInputType.number,
                                                    textInputAction: i < 5
                                                        ? TextInputAction.next
                                                        : TextInputAction.done,
                                                    inputFormatters: [
                                                      FilteringTextInputFormatter
                                                          .digitsOnly,
                                                    ],
                                                    style: AppType.mono(
                                                      context,
                                                      color: c.text1,
                                                    ).copyWith(fontSize: 18),
                                                    decoration: InputDecoration(
                                                      hintText: '•',
                                                      hintStyle: AppType.mono(
                                                        context,
                                                        color: c.text3,
                                                      ).copyWith(fontSize: 18),
                                                      counterText: '',
                                                      contentPadding:
                                                          EdgeInsets.zero,
                                                      filled: true,
                                                      fillColor: c.surface1,
                                                      border:
                                                          OutlineInputBorder(
                                                            borderRadius:
                                                                Radii.md,
                                                            borderSide:
                                                                BorderSide(
                                                                  color: c
                                                                      .borderSubtle,
                                                                ),
                                                          ),
                                                      enabledBorder:
                                                          OutlineInputBorder(
                                                            borderRadius:
                                                                Radii.md,
                                                            borderSide: BorderSide(
                                                              color:
                                                                  _digitControllers[i]
                                                                      .text
                                                                      .isNotEmpty
                                                                  ? c.brand
                                                                  : c.borderSubtle,
                                                            ),
                                                          ),
                                                      focusedBorder:
                                                          OutlineInputBorder(
                                                            borderRadius:
                                                                Radii.md,
                                                            borderSide:
                                                                BorderSide(
                                                                  color:
                                                                      c.brand,
                                                                  width: 2,
                                                                ),
                                                          ),
                                                    ),
                                                    onChanged: (v) =>
                                                        _handleDigitChanged(
                                                          i,
                                                          v,
                                                          isLoading,
                                                        ),
                                                    onSubmitted: (_) =>
                                                        _submit(),
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ],
                                      );
                                    },
                                  ),
                                  if (_otpError != null) ...[
                                    const SizedBox(height: Space.s8),
                                    Text(
                                      _otpError!,
                                      style: t.bodySmall?.copyWith(
                                        color: c.danger,
                                      ),
                                    ),
                                  ],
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
                                                s.pick(
                                                  en: 'Expires in ${_formatCountdown(_secondsRemaining)}',
                                                  am: 'ጊዜው ያልቃል ${_formatCountdown(_secondsRemaining)}',
                                                  om: 'Yeroon isaa ni xumurama ${_formatCountdown(_secondsRemaining)}',
                                                  ti: 'ግዜኡ የብቅዕ ${_formatCountdown(_secondsRemaining)}',
                                                ),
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
