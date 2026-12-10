import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../design/mediconnect_logo.dart';
import '../../../design/tokens.dart';
import 'auth_bloc.dart';
import 'widgets/auth_feedback_banner.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({
    super.key,
    required this.onBackToLogin,
  });

  final VoidCallback onBackToLogin;

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _fullNameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;

  @override
  void dispose() {
    _fullNameController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    context.read<AuthBloc>().add(AuthRegisterRequested(
          fullName: _fullNameController.text.trim(),
          phone: _phoneController.text.trim(),
          email: _emailController.text.trim(),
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

    String? errorMsg;
    if (authState is AuthUnauthenticated &&
        authState.message != null &&
        !authState.isSuccess) {
      errorMsg = authState.message;
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(s.register),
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
                        const Align(
                          alignment: Alignment.centerLeft,
                          child: MediConnectLogo(
                            size: 44,
                            borderRadius: Radii.md,
                          ),
                        ),
                        const SizedBox(height: Space.s12),
                        Text(
                          s.isAm
                              ? 'የታካሚ መለያ ይፍጠሩ'
                              : 'Patient registration',
                          style: t.headlineSmall,
                        ),
                        const SizedBox(height: Space.s8),
                        Text(
                          s.isAm
                              ? 'ስልክ ቁጥርዎ እርስዎን በልዩ ሁኔታ ይለያል፤ ኢሜይልዎ ለመግቢያ እና ኮድ ይጠቅማል።'
                              : 'Your Ethiopian phone number uniquely identifies your patient record; your email is used for login and OTP verification.',
                          style: t.bodyMedium?.copyWith(color: c.text2),
                        ),
                        AnimatedSwitcher(
                          duration: AppMotion.fast,
                          switchInCurve: AppMotion.ease,
                          switchOutCurve: AppMotion.ease,
                          child: errorMsg != null
                              ? Padding(
                                  key: ValueKey(errorMsg),
                                  padding:
                                      const EdgeInsets.only(top: Space.s16),
                                  child: AuthFeedbackBanner(message: errorMsg),
                                )
                              : const SizedBox.shrink(),
                        ),
                        const SizedBox(height: Space.s20),
                        TextFormField(
                          controller: _fullNameController,
                          textInputAction: TextInputAction.next,
                          decoration: InputDecoration(
                            labelText: s.fullNameLabel,
                            prefixIcon: const Icon(Icons.badge_outlined),
                          ),
                          validator: (v) => (v == null || v.trim().length < 2)
                              ? 'Enter your full name.'
                              : null,
                        ),
                        const SizedBox(height: Space.s16),
                        TextFormField(
                          controller: _phoneController,
                          keyboardType: TextInputType.phone,
                          textInputAction: TextInputAction.next,
                          decoration: InputDecoration(
                            labelText: s.phoneLabel,
                            prefixIcon: const Icon(Icons.phone_outlined),
                          ),
                          validator: (v) => (v == null || v.trim().length < 9)
                              ? 'Enter a valid Ethiopian phone number.'
                              : null,
                        ),
                        const SizedBox(height: Space.s16),
                        TextFormField(
                          controller: _emailController,
                          keyboardType: TextInputType.emailAddress,
                          textInputAction: TextInputAction.next,
                          decoration: InputDecoration(
                            labelText: s.emailLabel,
                            prefixIcon: const Icon(Icons.email_outlined),
                          ),
                          validator: (v) =>
                              (v == null || !v.contains('@'))
                                  ? 'Enter a valid email address.'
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
                          validator: (v) => (v == null || v.length < 8)
                              ? 'Use at least 8 characters.'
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
                              : Text(s.register),
                        ),
                        const SizedBox(height: Space.s12),
                        TextButton(
                          onPressed: isLoading ? null : widget.onBackToLogin,
                          child: Text(s.haveAccount),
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
