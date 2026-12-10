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

  @override
  void dispose() {
    _otpController.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    context.read<AuthBloc>().add(AuthVerifyOtpRequested(
          email: widget.email,
          otpCode: _otpController.text.trim(),
        ));
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<AppSettingsCubit>().state;
    final s = AppStrings(settings.language);
    final t = Theme.of(context).textTheme;
    final c = context.colors;
    final isLoading = context.watch<AuthBloc>().state is AuthLoading;

    return Scaffold(
      appBar: AppBar(title: Text(s.verifyEmailTitle)),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final edge = constraints.maxWidth >= 600 ? Space.s24 : Space.s16;
            return SingleChildScrollView(
              padding: EdgeInsets.all(edge),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Align(
                          alignment: Alignment.centerLeft,
                          child: MediConnectLogo(
                            size: 44,
                            borderRadius: Radii.md,
                          ),
                        ),
                        const SizedBox(height: Space.s12),
                        Text(s.otpSentHint, style: t.bodyLarge),
                        const SizedBox(height: Space.s8),
                        Text(
                          widget.email,
                          style: t.titleSmall?.copyWith(color: c.text2),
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
                        TextFormField(
                          controller: _otpController,
                          keyboardType: TextInputType.number,
                          maxLength: 6,
                          decoration: InputDecoration(
                            labelText: s.otpCodeLabel,
                            prefixIcon: const Icon(Icons.pin_outlined),
                          ),
                          validator: (v) => (v == null || v.trim().length != 6)
                              ? 'Enter the 6-digit code.'
                              : null,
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
                        const SizedBox(height: Space.s12),
                        OutlinedButton(
                          onPressed: isLoading
                              ? null
                              : () => context
                                  .read<AuthBloc>()
                                  .add(AuthResendOtpRequested(email: widget.email)),
                          child: Text(s.resendOtp),
                        ),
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
