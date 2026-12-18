import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/storage/login_preferences.dart';
import '../../../design/stitch_widgets.dart';
import '../../../design/tokens.dart';
import 'auth_bloc.dart';
import 'widgets/auth_feedback_banner.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({
    super.key,
    required this.onCreateAccount,
    this.onForgotPassword,
    this.onRegisterFacility,
    this.onBack,
    this.preferences,
  });

  final VoidCallback onCreateAccount;
  final VoidCallback? onForgotPassword;
  final VoidCallback? onRegisterFacility;
  final VoidCallback? onBack;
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
  Timer? _successBannerTimer;
  String? _scheduledSuccessMessage;
  String? _dismissedSuccessMessage;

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
    _successBannerTimer?.cancel();
    _identifierController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _scheduleSuccessBannerDismiss(String message) {
    if (_scheduledSuccessMessage == message) return;
    _scheduledSuccessMessage = message;
    _successBannerTimer?.cancel();
    _successBannerTimer = Timer(const Duration(milliseconds: 1500), () {
      if (!mounted) return;
      setState(() => _dismissedSuccessMessage = message);
    });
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
      if (feedbackSuccess && feedbackMessage != null) {
        if (feedbackMessage == _dismissedSuccessMessage) {
          feedbackMessage = null;
        } else {
          _scheduleSuccessBannerDismiss(feedbackMessage);
        }
      }
    }

    return Scaffold(
      body: SafeArea(
        top: false,
        child: MediConnectTealPage(
          header: MediConnectTealHeader(
            title: s.isAm ? 'እንኳን በደህና ተመለሱ' : 'Welcome back',
            subtitle: s.isAm
                ? 'ለመቀጠል በስልክ ቁጥርዎ ወይም በኢሜይልዎ ይግቡ።'
                : 'Sign in with your phone number or email to continue.',
          ),
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 448),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AnimatedSwitcher(
                      duration: AppMotion.medium,
                      switchInCurve: AppMotion.ease,
                      switchOutCurve: AppMotion.ease,
                      child: feedbackMessage != null
                          ? Padding(
                              key: ValueKey(feedbackMessage),
                              padding: const EdgeInsets.only(bottom: Space.s16),
                              child: AuthFeedbackBanner(
                                message: feedbackMessage,
                                isSuccess: feedbackSuccess,
                              ),
                            )
                          : const SizedBox.shrink(),
                    ),

                    // Stitch White Form Card
                    StitchCard(
                      padding: const EdgeInsets.all(Space.s16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(s.emailOrPhoneLabel, style: t.labelMedium),
                          const SizedBox(height: Space.s4),
                          TextFormField(
                            controller: _identifierController,
                            keyboardType: TextInputType.emailAddress,
                            textInputAction: TextInputAction.next,
                            decoration: const InputDecoration(
                              hintText: '+251 911 234 567',
                              prefixIcon: Icon(Icons.person_outline),
                            ),
                            validator: (v) => (v == null || v.trim().isEmpty)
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
                                      ? Icons.visibility_off_outlined
                                      : Icons.visibility_outlined,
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
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: Space.s8,
                            runSpacing: Space.s4,
                            children: [
                              InkWell(
                                borderRadius: Radii.sm,
                                onTap: () => _setRememberMe(!_rememberMe),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    SizedBox(
                                      width: 24,
                                      height: 24,
                                      child: Checkbox(
                                        value: _rememberMe,
                                        onChanged: (v) =>
                                            _setRememberMe(v ?? false),
                                      ),
                                    ),
                                    const SizedBox(width: Space.s8),
                                    Flexible(
                                      child: Text(
                                        s.isAm ? 'አስታውሰኝ' : 'Remember me',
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
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: Space.s8,
                                    ),
                                    minimumSize: const Size(44, 36),
                                  ),
                                  child: Text(s.forgotPassword),
                                ),
                            ],
                          ),
                          const SizedBox(height: Space.s16),
                          FilledButton(
                            onPressed: isLoading ? null : _submit,
                            child: isLoading
                                ? const SizedBox.square(
                                    dimension: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : Text(s.signIn),
                          ),
                        ],
                      ),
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
                          onPressed: isLoading ? null : widget.onCreateAccount,
                          child: Text(s.register),
                        ),
                      ],
                    ),
                    if (widget.onRegisterFacility != null) ...[
                      const SizedBox(height: Space.s12),
                      Center(
                        child: TextButton(
                          onPressed: isLoading
                              ? null
                              : widget.onRegisterFacility,
                          child: Text(
                            s.isAm
                                ? 'የጤና ተቋም ይመዝግቡ'
                                : 'Register a healthcare facility',
                          ),
                        ),
                      ),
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
