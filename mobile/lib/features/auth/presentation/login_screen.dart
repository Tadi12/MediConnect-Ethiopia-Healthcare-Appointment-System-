import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/storage/login_preferences.dart';
import '../../../design/animation/animated_controls.dart';
import '../../../design/animation/app_motion.dart';
import '../../../design/mediconnect_logo.dart';
import '../../../design/stitch_widgets.dart';
import '../../../design/tokens.dart';
import 'auth_bloc.dart';
import 'widgets/auth_feedback_banner.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({
    super.key,
    required this.onCreateAccount,
    this.onForgotPassword,
    this.preferences,
  });

  final VoidCallback onCreateAccount;
  final VoidCallback? onForgotPassword;
  final LoginPreferences? preferences;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _identifierController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;
  bool _rememberMe = true;

  late final LoginPreferences _loginPreferences =
      widget.preferences ?? SharedPreferencesLoginPreferences();

  @override
  void initState() {
    super.initState();
    _restoreRememberedLogin();
  }

  Future<void> _restoreRememberedLogin() async {
    final remembered = await _loginPreferences.load();
    if (!mounted || remembered == null) return;
    if (_identifierController.text.isNotEmpty) return;
    setState(() {
      _identifierController.text = remembered.identifier;
      _rememberMe = true;
    });
  }

  void _setRememberMe(bool value) {
    setState(() => _rememberMe = value);
    if (!value) {
      unawaited(_loginPreferences.clear());
      return;
    }
    final identifier = _identifierController.text.trim();
    if (identifier.isNotEmpty) {
      unawaited(
        _loginPreferences.save(RememberedLogin(identifier: identifier)),
      );
    }
  }

  @override
  void dispose() {
    _identifierController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    final identifier = _identifierController.text.trim();
    if (_rememberMe) {
      unawaited(
        _loginPreferences.save(RememberedLogin(identifier: identifier)),
      );
    } else {
      unawaited(_loginPreferences.clear());
    }
    context.read<AuthBloc>().add(
      AuthLoginRequested(
        identifier: identifier,
        password: _passwordController.text,
        rememberMe: _rememberMe,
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

    String? feedbackMessage;
    bool feedbackSuccess = false;
    if (authState is AuthUnauthenticated && authState.message != null) {
      feedbackMessage = authState.message;
      feedbackSuccess = authState.isSuccess;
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
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Top bar: Brand + Language Pill
                        StaggeredEntrance(
                          index: 0,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Row(
                                  children: [
                                    const MediConnectLogo(
                                      size: 28,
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
                              const SizedBox(width: Space.s8),
                              const MediConnectThemeToggle(),
                              const SizedBox(width: Space.s4),
                              _LanguagePillToggle(
                                language: settings.language,
                                onChanged: (lang) {
                                  if (settings.language != lang) {
                                    context
                                        .read<AppSettingsCubit>()
                                        .toggleLanguage();
                                  }
                                },
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: Space.s24),

                        // Centered Logo + Headline + Form Card
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            StaggeredEntrance(
                              index: 1,
                              fromScale: 0.92,
                              child: Center(
                                child: Container(
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    border: Border.all(color: c.borderSubtle),
                                    boxShadow: AppShadow.s1,
                                  ),
                                  child: const MediConnectLogo(
                                    size: 56,
                                    borderRadius: Radii.full,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: Space.s12),
                            Text(
                              s.isAm ? 'እንኳን በደህና ተመለሱ' : 'Welcome back',
                              style: t.headlineSmall,
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: Space.s4),
                            Text(
                              s.isAm ? 'ለመቀጠል በስልክ ቁጥርዎ ወይም በኢሜይልዎ ይግቡ።' : 'Sign in with your phone number or email to continue.',
                              style: t.bodyMedium?.copyWith(color: c.text2),
                              textAlign: TextAlign.center,
                            ),
                            AnimatedSwitcher(
                              duration: appMotionDuration(
                                context,
                                AppMotion.medium,
                              ),
                              switchInCurve: AppMotion.ease,
                              switchOutCurve: AppMotion.ease,
                              transitionBuilder: appFadeSlideTransition,
                              child: feedbackMessage != null
                                  ? Padding(
                                      key: ValueKey(feedbackMessage),
                                      padding: const EdgeInsets.only(
                                        top: Space.s16,
                                      ),
                                      child: AuthFeedbackBanner(
                                        message: feedbackMessage,
                                        isSuccess: feedbackSuccess,
                                      ),
                                    )
                                  : const SizedBox.shrink(),
                            ),
                            const SizedBox(height: Space.s20),

                            // Stitch White Form Card
                            StaggeredEntrance(
                              index: 2,
                              child: StitchCard(
                                padding: const EdgeInsets.all(Space.s16),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Text(
                                      s.emailOrPhoneLabel,
                                      style: t.labelMedium,
                                    ),
                                    const SizedBox(height: Space.s4),
                                    TextFormField(
                                      controller: _identifierController,
                                      keyboardType: TextInputType.emailAddress,
                                      textInputAction: TextInputAction.next,
                                      decoration: const InputDecoration(
                                        hintText: '+251 911 234 567',
                                        prefixIcon: Icon(Icons.person_outline),
                                      ),
                                      validator: (v) =>
                                          (v == null || v.trim().isEmpty)
                                          ? 'Enter your email or phone number.'
                                          : null,
                                    ),
                                    const SizedBox(height: Space.s16),
                                    Text(s.passwordLabel, style: t.labelMedium),
                                    const SizedBox(height: Space.s4),
                                    TextFormField(
                                      controller: _passwordController,
                                      obscureText: _obscurePassword,
                                      textInputAction: TextInputAction.done,
                                      onFieldSubmitted: (_) => _submit(),
                                      decoration: InputDecoration(
                                        hintText: s.isAm
                                            ? 'የይለፍ ቃልዎን ያስገቡ'
                                            : 'Enter your password',
                                        prefixIcon: const Icon(
                                          Icons.lock_outline,
                                        ),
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
                                            transitionBuilder:
                                                (child, animation) =>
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
                                                  ? Icons
                                                        .visibility_off_outlined
                                                  : Icons.visibility_outlined,
                                              key: ValueKey(_obscurePassword),
                                            ),
                                          ),
                                        ),
                                      ),
                                      validator: (v) => (v == null || v.isEmpty)
                                          ? 'Enter your password.'
                                          : null,
                                    ),
                                    const SizedBox(height: Space.s12),
                                    Wrap(
                                      alignment: WrapAlignment.spaceBetween,
                                      crossAxisAlignment:
                                          WrapCrossAlignment.center,
                                      spacing: Space.s8,
                                      runSpacing: Space.s4,
                                      children: [
                                        InkWell(
                                          borderRadius: Radii.sm,
                                          onTap: () =>
                                              _setRememberMe(!_rememberMe),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              SizedBox(
                                                width: 24,
                                                height: 24,
                                                child: Checkbox(
                                                  value: _rememberMe,
                                                  onChanged: (v) =>
                                                      _setRememberMe(
                                                        v ?? false,
                                                      ),
                                                ),
                                              ),
                                              const SizedBox(width: Space.s8),
                                              Flexible(
                                                child: Text(
                                                  s.isAm
                                                      ? 'አስታውሰኝ'
                                                      : 'Remember me',
                                                  style: t.bodyMedium?.copyWith(
                                                    color: c.text2,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        if (widget.onForgotPassword != null)
                                          TextButton(
                                            onPressed: isLoading
                                                ? null
                                                : widget.onForgotPassword,
                                            style: TextButton.styleFrom(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: Space.s8,
                                                  ),
                                              minimumSize: const Size(44, 36),
                                            ),
                                            child: Text(s.forgotPassword),
                                          ),
                                      ],
                                    ),
                                    const SizedBox(height: Space.s16),
                                    AnimatedButton(
                                      label: s.signIn,
                                      isLoading: isLoading,
                                      onPressed: _submit,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: Space.s24),

                        // Footer link
                        Wrap(
                          alignment: WrapAlignment.center,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: Space.s4,
                          children: [
                            Text(
                              s.isAm
                                  ? 'ለሜዲኮኔክት ኢትዮጵያ አዲስ ነዎት?'
                                  : 'New to MediConnect Ethiopia?',
                              style: t.bodyMedium?.copyWith(color: c.text2),
                              textAlign: TextAlign.center,
                            ),
                            TextButton(
                              onPressed: isLoading
                                  ? null
                                  : widget.onCreateAccount,
                              child: Text(s.register),
                            ),
                          ],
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

class _LanguagePillToggle extends StatelessWidget {
  const _LanguagePillToggle({required this.language, required this.onChanged});

  final AppLanguage language;
  final ValueChanged<AppLanguage> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    return Semantics(
      label: 'Switch language',
      child: Container(
        padding: const EdgeInsets.all(Space.s4),
        decoration: BoxDecoration(
          color: c.surface1,
          borderRadius: Radii.full,
          border: Border.all(color: c.borderSubtle),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _PillSegment(
              label: 'EN',
              selected: language == AppLanguage.en,
              onTap: () => onChanged(AppLanguage.en),
              textStyle: t.labelSmall,
            ),
            const SizedBox(width: Space.s2),
            _PillSegment(
              label: 'አማ',
              selected: language == AppLanguage.am,
              onTap: () => onChanged(AppLanguage.am),
              textStyle: t.labelSmall,
            ),
          ],
        ),
      ),
    );
  }
}

class _PillSegment extends StatelessWidget {
  const _PillSegment({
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
      borderRadius: Radii.full,
      onTap: onTap,
      child: AnimatedContainer(
        duration: AppMotion.fast,
        curve: AppMotion.ease,
        padding: const EdgeInsets.symmetric(
          horizontal: Space.s12,
          vertical: Space.s4,
        ),
        decoration: BoxDecoration(
          color: selected ? c.brand : Colors.transparent,
          borderRadius: Radii.full,
        ),
        child: Text(
          label,
          style: textStyle?.copyWith(
            color: selected ? c.onBrand : c.text2,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
