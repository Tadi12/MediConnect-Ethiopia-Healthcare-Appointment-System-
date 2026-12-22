import 'package:material_ui/material_ui.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../design/mediconnect_logo.dart';
import '../../../design/stitch_widgets.dart';
import '../../../design/tokens.dart';
import '../data/auth_api_client.dart';
import 'widgets/auth_feedback_banner.dart';
import '../../../../core/utils/error_message.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({
    super.key,
    required this.api,
    required this.onDone,
  });

  final AuthGateway api;
  final VoidCallback onDone;

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _emailController = TextEditingController();
  final _otpController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  bool _codeSent = false;
  String? _busyAction;
  bool get _busy => _busyAction != null;
  bool _obscurePassword = true;
  String? _feedback;
  bool _feedbackSuccess = false;

  @override
  void dispose() {
    _emailController.dispose();
    _otpController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _sendResetCode() async {
    final email = _emailController.text.trim();
    if (!email.contains('@')) {
      setState(() {
        _feedback = 'Enter a valid email address.';
        _feedbackSuccess = false;
      });
      return;
    }
    setState(() {
      _busyAction = 'send';
      _feedback = null;
    });
    try {
      await widget.api.forgotPassword(email: email);
      if (!mounted) return;
      setState(() {
        _codeSent = true;
        _feedback =
            'If an account exists, a 6-digit code was sent to $email.';
        _feedbackSuccess = true;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _feedback = errorMessageOf(e);
        _feedbackSuccess = false;
      });
    } finally {
      if (mounted) setState(() => _busyAction = null);
    }
  }

  Future<void> _resetPassword() async {
    if (_otpController.text.trim().length != 6 ||
        _passwordController.text.length < 8) {
      setState(() {
        _feedback = 'Enter the 6-digit code and an 8+ character password.';
        _feedbackSuccess = false;
      });
      return;
    }
    if (_confirmPasswordController.text.isNotEmpty &&
        _confirmPasswordController.text != _passwordController.text) {
      setState(() {
        _feedback = 'Passwords do not match.';
        _feedbackSuccess = false;
      });
      return;
    }
    setState(() {
      _busyAction = 'reset';
      _feedback = null;
    });
    try {
      await widget.api.resetPassword(
        email: _emailController.text.trim(),
        otpCode: _otpController.text.trim(),
        newPassword: _passwordController.text,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Password reset successful. Please sign in.'),
          duration: Duration(milliseconds: 1500),
        ),
      );
      widget.onDone();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _feedback = errorMessageOf(e);
        _feedbackSuccess = false;
      });
    } finally {
      if (mounted) setState(() => _busyAction = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = context.colors;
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
                    minHeight: (constraints.maxHeight - Space.s40)
                        .clamp(0.0, double.infinity),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          StitchIconButton(
                            icon: Icons.arrow_back,
                            tooltip: appStringsOf(context).t('Back to Login'),
                            visualSize: 36,
                            iconSize: 18,
                            onPressed: _busy ? null : widget.onDone,
                          ),
                        ],
                      ),
                      const SizedBox(height: Space.s24),

                      Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Center(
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
                          const SizedBox(height: Space.s12),
                          Text(
                            _codeSent ? 'Set new password' : 'Reset password',
                            style: t.headlineSmall,
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: Space.s4),
                          Text(
                            _codeSent
                                ? 'Create a strong password for ${_emailController.text.trim()}.'
                                : 'Enter your registered email address and we will send a 6-digit verification code.',
                            style: t.bodyMedium?.copyWith(color: c.text2),
                            textAlign: TextAlign.center,
                          ),
                          AnimatedSwitcher(
                            duration: AppMotion.fast,
                            switchInCurve: AppMotion.ease,
                            switchOutCurve: AppMotion.ease,
                            child: _feedback != null
                                ? Padding(
                                    key: ValueKey(_feedback),
                                    padding:
                                        const EdgeInsets.only(top: Space.s16),
                                    child: AuthFeedbackBanner(
                                      message: _feedback!,
                                      isSuccess: _feedbackSuccess,
                                    ),
                                  )
                                : const SizedBox.shrink(),
                          ),
                          const SizedBox(height: Space.s20),

                          StitchCard(
                            padding: const EdgeInsets.all(Space.s16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (!_codeSent) ...[
                                  Text('Email address', style: t.labelMedium),
                                  const SizedBox(height: Space.s4),
                                  TextField(
                                    controller: _emailController,
                                    keyboardType: TextInputType.emailAddress,
                                    decoration: const InputDecoration(
                                      hintText:
                                          'selamawit.tesfaye@ethiomail.et',
                                      prefixIcon: Icon(Icons.mail_outline),
                                    ),
                                  ),
                                  const SizedBox(height: Space.s16),
                                  FilledButton(
                                    onPressed: _busy ? null : _sendResetCode,
                                    child: _busy
                                        ? SizedBox(
                                            width: 20,
                                            height: 20,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: c.onBrand,
                                            ),
                                          )
                                        : const Text('Send Reset Code'),
                                  ),
                                  const SizedBox(height: Space.s16),
                                  Container(
                                    padding: const EdgeInsets.all(Space.s12),
                                    decoration: BoxDecoration(
                                      color: c.primaryContainer,
                                      borderRadius: Radii.md,
                                    ),
                                    child: Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Icon(
                                          Icons.info_outline,
                                          size: 18,
                                          color: c.onPrimaryContainer,
                                        ),
                                        const SizedBox(width: Space.s8),
                                        Expanded(
                                          child: Text(
                                            'Check your inbox or spam folder. Your 6-digit verification code expires in 10 minutes.',
                                            style: t.bodySmall?.copyWith(
                                              color: c.onPrimaryContainer,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ] else ...[
                                  Text(
                                    '6-digit reset code',
                                    style: t.labelMedium,
                                  ),
                                  const SizedBox(height: Space.s4),
                                  TextField(
                                    controller: _otpController,
                                    keyboardType: TextInputType.number,
                                    maxLength: 6,
                                    decoration: const InputDecoration(
                                      hintText: '123456',
                                      prefixIcon: Icon(Icons.pin_outlined),
                                    ),
                                  ),
                                  const SizedBox(height: Space.s12),
                                  Text('New password', style: t.labelMedium),
                                  const SizedBox(height: Space.s4),
                                  TextField(
                                    controller: _passwordController,
                                    obscureText: _obscurePassword,
                                    decoration: InputDecoration(
                                      hintText: 'At least 8 characters',
                                      prefixIcon:
                                          const Icon(Icons.lock_outline),
                                      suffixIcon: IconButton(
                                        tooltip: _obscurePassword
                                            ? 'Show password'
                                            : 'Hide password',
                                        onPressed: () => setState(
                                          () => _obscurePassword =
                                              !_obscurePassword,
                                        ),
                                        icon: Icon(
                                          _obscurePassword
                                              ? Icons.visibility_off_outlined
                                              : Icons.visibility_outlined,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: Space.s12),
                                  Text(
                                    'Confirm new password',
                                    style: t.labelMedium,
                                  ),
                                  const SizedBox(height: Space.s4),
                                  TextField(
                                    controller: _confirmPasswordController,
                                    obscureText: _obscurePassword,
                                    decoration: const InputDecoration(
                                      hintText: 'Re-enter your new password',
                                      prefixIcon: Icon(Icons.lock_outline),
                                    ),
                                  ),
                                  const SizedBox(height: Space.s16),
                                  Container(
                                    padding: const EdgeInsets.all(Space.s12),
                                    decoration: BoxDecoration(
                                      color: c.primaryContainer,
                                      borderRadius: Radii.md,
                                    ),
                                    child: Row(
                                      children: [
                                        Icon(
                                          Icons.verified_user_outlined,
                                          size: 18,
                                          color: c.onPrimaryContainer,
                                        ),
                                        const SizedBox(width: Space.s8),
                                        Expanded(
                                          child: Text(
                                            'Use at least 8 characters with a mix of letters and numbers.',
                                            style: t.bodySmall?.copyWith(
                                              color: c.onPrimaryContainer,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: Space.s16),
                                  FilledButton(
                                    onPressed: _busy ? null : _resetPassword,
                                    child: _busyAction == 'reset'
                                        ? SizedBox(
                                            width: 20,
                                            height: 20,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: c.onBrand,
                                            ),
                                          )
                                        : const Text('Update Password'),
                                  ),
                                  const SizedBox(height: Space.s8),
                                  TextButton(
                                    onPressed: _busy ? null : _sendResetCode,
                                    child: const Text('Resend reset code'),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: Space.s24),

                      Wrap(
                        alignment: WrapAlignment.center,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: Space.s4,
                        children: [
                          Text(
                            'Remembered your password?',
                            style: t.bodyMedium?.copyWith(color: c.text2),
                            textAlign: TextAlign.center,
                          ),
                          TextButton(
                            onPressed: _busy ? null : widget.onDone,
                            child: const Text('Back to Login'),
                          ),
                        ],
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
