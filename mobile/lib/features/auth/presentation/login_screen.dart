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
          Semantics(
            label: 'Switch language',
            button: true,
            child: TextButton(
              onPressed: () =>
                  context.read<AppSettingsCubit>().toggleLanguage(),
              child: Text(settings.language == AppLanguage.en ? 'አማ' : 'EN'),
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
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Align(
                          alignment: Alignment.centerLeft,
                          child: const MediConnectLogo(
                            size: 56,
                            borderRadius: Radii.md,
                          ),
                        ),
                        const SizedBox(height: Space.s16),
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
              ),
            );
          },
        ),
      ),
    );
  }
}
