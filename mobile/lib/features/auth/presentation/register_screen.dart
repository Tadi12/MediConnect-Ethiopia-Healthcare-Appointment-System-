import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../design/animation/animated_controls.dart';
import '../../../design/animation/app_motion.dart';
import '../../../design/mediconnect_logo.dart';
import '../../../design/stitch_widgets.dart';
import '../../../design/tokens.dart';
import 'auth_bloc.dart';
import 'widgets/auth_feedback_banner.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key, required this.onBackToLogin});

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
  final _confirmPasswordController = TextEditingController();
  bool _obscurePassword = true;
  bool _acceptedTerms = true;

  @override
  void dispose() {
    _fullNameController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    if (!_acceptedTerms) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please accept the Terms of Service to continue.'),
        ),
      );
      return;
    }
    context.read<AuthBloc>().add(
      AuthRegisterRequested(
        fullName: _fullNameController.text.trim(),
        phone: _phoneController.text.trim(),
        email: _emailController.text.trim(),
        password: _passwordController.text,
      ),
    );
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
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Top bar matching Stitch patient_registration
                        StaggeredEntrance(
                          index: 0,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              StitchIconButton(
                                icon: Icons.arrow_back,
                                tooltip: 'Go back',
                                onPressed: isLoading
                                    ? null
                                    : widget.onBackToLogin,
                              ),
                              Expanded(
                                child: Center(
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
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
                              ),
                              const MediConnectThemeToggle(),
                            ],
                          ),
                        ),
                        const SizedBox(height: Space.s20),

                        StaggeredEntrance(
                          index: 1,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                s.isAm
                                    ? 'የታካሚ መለያ ይፍጠሩ'
                                    : 'Create Patient Account',
                                style: t.headlineSmall,
                              ),
                              const SizedBox(height: Space.s4),
                              Text(
                                s.isAm
                                    ? 'የተረጋገጡ ሆስፒታሎችን ለመፈለግ እና ቀጠሮዎችን ለመያዝ ይመዝገቡ።'
                                    : 'Register as a patient to search verified hospitals, book doctor appointments, and manage your visits.',
                                style: t.bodyMedium?.copyWith(color: c.text2),
                              ),
                            ],
                          ),
                        ),
                        AnimatedSwitcher(
                          duration: appMotionDuration(
                            context,
                            AppMotion.medium,
                          ),
                          switchInCurve: AppMotion.ease,
                          switchOutCurve: AppMotion.ease,
                          transitionBuilder: appFadeSlideTransition,
                          child: errorMsg != null
                              ? Padding(
                                  key: ValueKey(errorMsg),
                                  padding: const EdgeInsets.only(
                                    top: Space.s16,
                                  ),
                                  child: AuthFeedbackBanner(message: errorMsg),
                                )
                              : const SizedBox.shrink(),
                        ),
                        const SizedBox(height: Space.s20),

                        StaggeredEntrance(
                          index: 2,
                          child: StitchCard(
                            padding: const EdgeInsets.all(Space.s16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(s.fullNameLabel, style: t.labelMedium),
                                const SizedBox(height: Space.s4),
                                TextFormField(
                                  controller: _fullNameController,
                                  textCapitalization: TextCapitalization.words,
                                  textInputAction: TextInputAction.next,
                                  decoration: const InputDecoration(
                                    hintText: 'Selamawit Tesfaye',
                                    prefixIcon: Icon(Icons.person_outline),
                                  ),
                                  validator: (v) =>
                                      (v == null || v.trim().length < 2)
                                      ? 'Enter your full name.'
                                      : null,
                                ),
                                const SizedBox(height: Space.s16),
                                Text(s.phoneLabel, style: t.labelMedium),
                                const SizedBox(height: Space.s4),
                                TextFormField(
                                  controller: _phoneController,
                                  keyboardType: TextInputType.phone,
                                  textInputAction: TextInputAction.next,
                                  decoration: const InputDecoration(
                                    hintText: '+251 911 234 567',
                                    prefixIcon: Icon(Icons.phone_outlined),
                                  ),
                                  validator: (v) {
                                    final cleaned = (v ?? '').replaceAll(
                                      RegExp(r'[\s-]'),
                                      '',
                                    );
                                    final valid = RegExp(
                                      r'^(?:\+251|251|0)[79]\d{8}$',
                                    ).hasMatch(cleaned);
                                    return valid
                                        ? null
                                        : 'Enter a valid Ethiopian phone (+2519... or 09...).';
                                  },
                                ),
                                const SizedBox(height: Space.s16),
                                Text(s.emailLabel, style: t.labelMedium),
                                const SizedBox(height: Space.s4),
                                TextFormField(
                                  controller: _emailController,
                                  keyboardType: TextInputType.emailAddress,
                                  textInputAction: TextInputAction.next,
                                  decoration: const InputDecoration(
                                    hintText: 'selamawit@example.et',
                                    prefixIcon: Icon(Icons.mail_outline),
                                  ),
                                  validator: (v) =>
                                      (v == null || !v.contains('@'))
                                      ? 'Enter a valid email address.'
                                      : null,
                                ),
                                const SizedBox(height: Space.s16),
                                Text(s.passwordLabel, style: t.labelMedium),
                                const SizedBox(height: Space.s4),
                                TextFormField(
                                  controller: _passwordController,
                                  obscureText: _obscurePassword,
                                  textInputAction: TextInputAction.next,
                                  decoration: InputDecoration(
                                    hintText: 'At least 8 characters',
                                    prefixIcon: const Icon(Icons.lock_outline),
                                    suffixIcon: IconButton(
                                      tooltip: _obscurePassword
                                          ? 'Show password'
                                          : 'Hide password',
                                      onPressed: () => setState(
                                        () => _obscurePassword =
                                            !_obscurePassword,
                                      ),
                                      icon: AnimatedSwitcher(
                                        duration: appMotionDuration(
                                          context,
                                          AppMotion.fast,
                                        ),
                                        switchInCurve: AppMotion.ease,
                                        switchOutCurve: AppMotion.ease,
                                        transitionBuilder: (child, animation) =>
                                            ScaleTransition(
                                              scale: Tween<double>(
                                                begin: 0.9,
                                                end: 1,
                                              ).animate(animation),
                                              child: FadeTransition(
                                                opacity: animation,
                                                child: child,
                                              ),
                                            ),
                                        child: Icon(
                                          _obscurePassword
                                              ? Icons.visibility_off_outlined
                                              : Icons.visibility_outlined,
                                          key: ValueKey(_obscurePassword),
                                        ),
                                      ),
                                    ),
                                  ),
                                  validator: (v) => (v == null || v.length < 8)
                                      ? 'Password must be at least 8 characters.'
                                      : null,
                                ),
                                const SizedBox(height: Space.s16),
                                Text(
                                  s.isAm ? 'የይለፍ ቃል ያረጋግጡ' : 'Confirm password',
                                  style: t.labelMedium,
                                ),
                                const SizedBox(height: Space.s4),
                                TextFormField(
                                  controller: _confirmPasswordController,
                                  obscureText: _obscurePassword,
                                  textInputAction: TextInputAction.done,
                                  onFieldSubmitted: (_) => _submit(),
                                  decoration: const InputDecoration(
                                    hintText: 'Re-enter password',
                                    prefixIcon: Icon(Icons.lock_outline),
                                  ),
                                  validator: (v) =>
                                      v != _passwordController.text
                                      ? 'Passwords do not match.'
                                      : null,
                                ),
                                const SizedBox(height: Space.s12),
                                InkWell(
                                  borderRadius: Radii.sm,
                                  onTap: () => setState(
                                    () => _acceptedTerms = !_acceptedTerms,
                                  ),
                                  child: Row(
                                    children: [
                                      SizedBox(
                                        width: 24,
                                        height: 24,
                                        child: Checkbox(
                                          value: _acceptedTerms,
                                          onChanged: (v) => setState(
                                            () => _acceptedTerms = v ?? true,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: Space.s8),
                                      Expanded(
                                        child: Text(
                                          s.isAm
                                              ? 'የአገልግሎት ውሎችን እና የግላዊነት ፖሊሲን እቀበላለሁ።'
                                              : 'I agree to the Terms of Service and Privacy Policy.',
                                          style: t.bodySmall?.copyWith(
                                            color: c.text2,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: Space.s16),
                                AnimatedButton(
                                  label: s.register,
                                  isLoading: isLoading,
                                  onPressed: _submit,
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: Space.s16),
                        StaggeredEntrance(
                          index: 3,
                          child: Wrap(
                            alignment: WrapAlignment.center,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: Space.s4,
                            children: [
                              Text(
                                s.isAm
                                    ? 'ቀድሞውኑ መለያ አለዎት?'
                                    : 'Already have an account?',
                                style: t.bodyMedium?.copyWith(color: c.text2),
                                textAlign: TextAlign.center,
                              ),
                              TextButton(
                                onPressed: isLoading
                                    ? null
                                    : widget.onBackToLogin,
                                child: Text(s.signIn),
                              ),
                            ],
                          ),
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
