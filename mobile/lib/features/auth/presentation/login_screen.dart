import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../design/mediconnect_logo.dart';
import '../../../design/tokens.dart';
import 'auth_bloc.dart';
import 'widgets/auth_feedback_banner.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({
    super.key,
    required this.onCreateAccount,
    this.onForgotPassword,
  });

  final VoidCallback onCreateAccount;
  final VoidCallback? onForgotPassword;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _identifierController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;

  @override
  void dispose() {
    _identifierController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    context.read<AuthBloc>().add(AuthLoginRequested(
          identifier: _identifierController.text.trim(),
          password: _passwordController.text,
        ));
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<AppSettingsCubit>().state;
    final s = AppStrings(settings.language);
    final t = Theme.of(context).textTheme;
    final c = context.colors;
    final authState = context.watch<AuthBloc>().state;
    final isLoading = authState is AuthLoading;

    String? feedbackMessage;
    bool feedbackSuccess = false;
    if (authState is AuthUnauthenticated && authState.message != null) {
      feedbackMessage = authState.message;
      feedbackSuccess = authState.isSuccess;
    }

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            const MediConnectLogo(size: 24),
            const SizedBox(width: Space.s8),
            Expanded(child: Text(s.appTitle)),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: Space.s8),
            child: _LanguageSegmentedToggle(
              language: settings.language,
              onChanged: (lang) {
                if (settings.language != lang) {
                  context.read<AppSettingsCubit>().toggleLanguage();
                }
              },
            ),
          ),
        ],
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
                        Container(
                          padding: const EdgeInsets.all(Space.s16),
                          decoration: BoxDecoration(
                            color: c.surface1,
                            borderRadius: Radii.lg,
                            border: Border.all(color: c.borderSubtle),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const MediConnectLogo(
                                    size: 48,
                                    borderRadius: Radii.md,
                                  ),
                                  const SizedBox(width: Space.s12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          s.isAm
                                              ? 'በኢትዮጵያ የታመኑ ሐኪሞችን ይያዙ'
                                              : 'Book trusted doctors across Ethiopia',
                                          style: t.titleMedium,
                                        ),
                                        const SizedBox(height: Space.s2),
                                        Text(
                                          s.isAm
                                              ? 'ሆስፒታሎችን ያግኙ፣ ሐኪም ይምረጡ እና በQR ቲኬት ይግቡ።'
                                              : 'Find verified facilities, select a doctor, and check in with QR.',
                                          style: t.bodySmall
                                              ?.copyWith(color: c.text2),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: Space.s12),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: Space.s12,
                                  vertical: Space.s8,
                                ),
                                decoration: BoxDecoration(
                                  color: c.bg,
                                  borderRadius: Radii.md,
                                  border: Border.all(color: c.borderSubtle),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.verified_outlined,
                                      size: 18,
                                      color: c.success,
                                    ),
                                    const SizedBox(width: Space.s8),
                                    Expanded(
                                      child: Text(
                                        s.isAm
                                            ? 'ቀጠሮ ተረጋግጧል · ፈጣን የQR መግቢያ'
                                            : 'Appointment approved · Instant QR check-in',
                                        style: t.labelMedium
                                            ?.copyWith(color: c.text1),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: Space.s20),
                        Text(s.signIn, style: t.headlineSmall),
                        const SizedBox(height: Space.s8),
                        Text(
                          s.isAm
                              ? 'ቀጠሮዎችዎን ለማስተዳደር በኢሜይልዎ ይግቡ።'
                              : 'Sign in with your email address or phone number.',
                          style: t.bodyMedium?.copyWith(color: c.text2),
                        ),
                        AnimatedSwitcher(
                          duration: AppMotion.fast,
                          switchInCurve: AppMotion.ease,
                          switchOutCurve: AppMotion.ease,
                          child: feedbackMessage != null
                              ? Padding(
                                  key: ValueKey(feedbackMessage),
                                  padding:
                                      const EdgeInsets.only(top: Space.s16),
                                  child: AuthFeedbackBanner(
                                    message: feedbackMessage,
                                    isSuccess: feedbackSuccess,
                                  ),
                                )
                              : const SizedBox.shrink(),
                        ),
                        const SizedBox(height: Space.s24),
                        TextFormField(
                          controller: _identifierController,
                          keyboardType: TextInputType.emailAddress,
                          textInputAction: TextInputAction.next,
                          decoration: InputDecoration(
                            labelText: s.emailOrPhoneLabel,
                            prefixIcon: const Icon(Icons.person_outline),
                          ),
                          validator: (v) => (v == null || v.trim().isEmpty)
                              ? 'Enter your email or phone number.'
                              : null,
                        ),
                        const SizedBox(height: Space.s16),
                        TextFormField(
                          controller: _passwordController,
                          obscureText: _obscurePassword,
                          textInputAction: TextInputAction.done,
                          onFieldSubmitted: (_) => _submit(),
                          decoration: InputDecoration(
                            labelText: s.passwordLabel,
                            prefixIcon: const Icon(Icons.lock_outline),
                            suffixIcon: IconButton(
                              tooltip: _obscurePassword
                                  ? 'Show password'
                                  : 'Hide password',
                              onPressed: () => setState(
                                () => _obscurePassword = !_obscurePassword,
                              ),
                              icon: Icon(
                                _obscurePassword
                                    ? Icons.visibility_outlined
                                    : Icons.visibility_off_outlined,
                              ),
                            ),
                          ),
                          validator: (v) => (v == null || v.isEmpty)
                              ? 'Enter your password.'
                              : null,
                        ),
                        const SizedBox(height: Space.s24),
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
                              : Text(s.signIn),
                        ),
                        const SizedBox(height: Space.s12),
                        OutlinedButton(
                          onPressed: isLoading ? null : widget.onCreateAccount,
                          child: Text(s.noAccount),
                        ),
                        if (widget.onForgotPassword != null) ...[
                          const SizedBox(height: Space.s8),
                          TextButton(
                            onPressed: isLoading ? null : widget.onForgotPassword,
                            child: Text(s.forgotPassword),
                          ),
                        ],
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

class _LanguageSegmentedToggle extends StatelessWidget {
  const _LanguageSegmentedToggle({
    required this.language,
    required this.onChanged,
  });

  final AppLanguage language;
  final ValueChanged<AppLanguage> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    return Semantics(
      label: 'Switch language',
      child: Container(
        padding: const EdgeInsets.all(Space.s2),
        decoration: BoxDecoration(
          color: c.surface1,
          borderRadius: Radii.md,
          border: Border.all(color: c.borderSubtle),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _SegmentButton(
              label: 'EN',
              selected: language == AppLanguage.en,
              onTap: () => onChanged(AppLanguage.en),
              textStyle: t.labelMedium,
            ),
            _SegmentButton(
              label: 'አማ',
              selected: language == AppLanguage.am,
              onTap: () => onChanged(AppLanguage.am),
              textStyle: t.labelMedium,
            ),
          ],
        ),
      ),
    );
  }
}

class _SegmentButton extends StatelessWidget {
  const _SegmentButton({
    required this.label,
    required this.selected,
    required this.onTap,
    required this.textStyle,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final TextStyle? textStyle;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return InkWell(
      borderRadius: Radii.sm,
      onTap: onTap,
      child: AnimatedContainer(
        duration: AppMotion.fast,
        curve: AppMotion.ease,
        padding: const EdgeInsets.symmetric(
          horizontal: Space.s8,
          vertical: Space.s4,
        ),
        decoration: BoxDecoration(
          color: selected ? c.bg : c.surface1,
          borderRadius: Radii.sm,
          border: Border.all(
            color: selected ? c.brand : c.surface1,
          ),
        ),
        child: Text(
          label,
          style: textStyle?.copyWith(
            color: selected ? c.brand : c.text2,
          ),
        ),
      ),
    );
  }
}
