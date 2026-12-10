import 'package:flutter/material.dart';
import '../../../design/mediconnect_logo.dart';
import '../../../design/tokens.dart';
import '../data/auth_api_client.dart';
import 'widgets/auth_feedback_banner.dart';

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
  bool _codeSent = false;
  bool _busy = false;
  bool _obscurePassword = true;
  String? _feedback;
  bool _feedbackSuccess = false;

  @override
  void dispose() {
    _emailController.dispose();
    _otpController.dispose();
    _passwordController.dispose();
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
      _busy = true;
      _feedback = null;
    });
    try {
      await widget.api.forgotPassword(email: email);
      if (!mounted) return;
      setState(() {
        _codeSent = true;
        _feedback = 'If an account exists, a 6-digit code was sent to $email.';
        _feedbackSuccess = true;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _feedback = e.toString().replaceFirst('Exception: ', '');
        _feedbackSuccess = false;
      });
    } finally {
      if (mounted) setState(() => _busy = false);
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
    setState(() {
      _busy = true;
      _feedback = null;
    });
    try {
      await widget.api.resetPassword(
        email: _emailController.text.trim(),
        otpCode: _otpController.text.trim(),
        newPassword: _passwordController.text,
      );
      if (!mounted) return;
      widget.onDone();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _feedback = e.toString().replaceFirst('Exception: ', '');
        _feedbackSuccess = false;
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = context.colors;

    return Scaffold(
      appBar: AppBar(title: const Text('Reset password')),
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
                      Text('Recover your account', style: t.headlineSmall),
                      const SizedBox(height: Space.s8),
                      Text(
                        'We will send a 6-digit reset code to your verified email via Brevo.',
                        style: t.bodyMedium?.copyWith(color: c.text2),
                      ),
                      AnimatedSwitcher(
                        duration: AppMotion.fast,
                        switchInCurve: AppMotion.ease,
                        switchOutCurve: AppMotion.ease,
                        child: _feedback != null
                            ? Padding(
                                key: ValueKey(_feedback),
                                padding: const EdgeInsets.only(top: Space.s16),
                                child: AuthFeedbackBanner(
                                  message: _feedback!,
                                  isSuccess: _feedbackSuccess,
                                ),
                              )
                            : const SizedBox.shrink(),
                      ),
                      const SizedBox(height: Space.s20),
                      TextField(
                        controller: _emailController,
                        enabled: !_codeSent,
                        keyboardType: TextInputType.emailAddress,
                        decoration: const InputDecoration(
                          labelText: 'Email address',
                          prefixIcon: Icon(Icons.email_outlined),
                        ),
                      ),
                      AnimatedSize(
                        duration: AppMotion.medium,
                        curve: AppMotion.ease,
                        child: _codeSent
                            ? Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  const SizedBox(height: Space.s16),
                                  TextField(
                                    controller: _otpController,
                                    keyboardType: TextInputType.number,
                                    maxLength: 6,
                                    decoration: const InputDecoration(
                                      labelText: '6-digit verification code',
                                      prefixIcon: Icon(Icons.pin_outlined),
                                    ),
                                  ),
                                  const SizedBox(height: Space.s16),
                                  TextField(
                                    controller: _passwordController,
                                    obscureText: _obscurePassword,
                                    decoration: InputDecoration(
                                      labelText: 'New password (min 8 chars)',
                                      prefixIcon:
                                          const Icon(Icons.lock_outline),
                                      suffixIcon: IconButton(
                                        tooltip: _obscurePassword
                                            ? 'Show password'
                                            : 'Hide password',
                                        onPressed: () => setState(() =>
                                            _obscurePassword =
                                                !_obscurePassword),
                                        icon: Icon(
                                          _obscurePassword
                                              ? Icons.visibility_outlined
                                              : Icons.visibility_off_outlined,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              )
                            : const SizedBox.shrink(),
                      ),
                      const SizedBox(height: Space.s24),
                      FilledButton(
                        onPressed:
                            _busy ? null : (_codeSent ? _resetPassword : _sendResetCode),
                        child: _busy
                            ? SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: c.onBrand,
                                ),
                              )
                            : Text(
                                _codeSent ? 'Update password' : 'Send reset code',
                              ),
                      ),
                      const SizedBox(height: Space.s12),
                      TextButton(
                        onPressed: _busy ? null : widget.onDone,
                        child: const Text('Back to sign in'),
                      ),
                    ],
                  ),
                ),
              );
          },
        ),
      ),
    );
  }
}
