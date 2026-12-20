import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/utils/error_message.dart';
import '../../../design/stitch_widgets.dart';
import '../../../design/tokens.dart';
import '../data/auth_api_client.dart';
import 'widgets/auth_feedback_banner.dart';

class ChangePasswordScreen extends StatefulWidget {
  const ChangePasswordScreen({
    super.key,
    required this.accessToken,
    this.apiClient,
  });

  final String accessToken;
  final AuthApiClient? apiClient;

  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _currentCtrl = TextEditingController();
  final _newCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();

  late final AuthApiClient _api = widget.apiClient ?? AuthApiClient();
  bool _obscureCurrent = true;
  bool _obscureNew = true;
  bool _obscureConfirm = true;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _currentCtrl.dispose();
    _newCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await _api.changePassword(
        accessToken: widget.accessToken,
        currentPassword: _currentCtrl.text,
        newPassword: _newCtrl.text,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Password updated successfully.'),
          duration: Duration(milliseconds: 1500),
        ),
      );
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = errorMessageOf(e);
        _saving = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = context.colors;

    return Scaffold(
      body: SafeArea(
        top: false,
        child: MediConnectTealPage(
          header: MediConnectTealHeader(
            centerTitle: true,
            title: 'Change password',
            onBack: () => Navigator.of(context).maybePop(),
          ),
          bodyBackgroundColor: c.surface1,
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  Space.s16,
                  Space.s24,
                  Space.s16,
                  Space.s32,
                ),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Enter your current password and choose a new password of at least 8 characters.',
                        style: t.bodyMedium?.copyWith(color: c.text2),
                      ),
                      const SizedBox(height: Space.s20),
                      if (_error != null) ...[
                        AuthFeedbackBanner(message: _error!),
                        const SizedBox(height: Space.s16),
                      ],
                      TextFormField(
                        controller: _currentCtrl,
                        enabled: !_saving,
                        obscureText: _obscureCurrent,
                        textInputAction: TextInputAction.next,
                        decoration: InputDecoration(
                          labelText: appStringsOf(context).t('Current password'),
                          prefixIcon: const Icon(Icons.lock_outline),
                          suffixIcon: IconButton(
                            tooltip: _obscureCurrent
                                ? appStringsOf(context).t('Show password')
                                : appStringsOf(context).t('Hide password'),
                            onPressed: () => setState(
                              () => _obscureCurrent = !_obscureCurrent,
                            ),
                            icon: Icon(
                              _obscureCurrent
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                            ),
                          ),
                        ),
                        validator: (v) => (v == null || v.isEmpty)
                            ? 'Enter your current password.'
                            : null,
                      ),
                      const SizedBox(height: Space.s16),
                      TextFormField(
                        controller: _newCtrl,
                        enabled: !_saving,
                        obscureText: _obscureNew,
                        textInputAction: TextInputAction.next,
                        decoration: InputDecoration(
                          labelText: appStringsOf(context).t('New password'),
                          prefixIcon: const Icon(Icons.lock_reset_outlined),
                          suffixIcon: IconButton(
                            tooltip: _obscureNew
                                ? appStringsOf(context).t('Show password')
                                : appStringsOf(context).t('Hide password'),
                            onPressed: () =>
                                setState(() => _obscureNew = !_obscureNew),
                            icon: Icon(
                              _obscureNew
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                            ),
                          ),
                        ),
                        validator: (v) {
                          if (v == null || v.length < 8) {
                            return 'Enter at least 8 characters.';
                          }
                          if (v == _currentCtrl.text) {
                            return 'New password must differ from current password.';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: Space.s16),
                      TextFormField(
                        controller: _confirmCtrl,
                        enabled: !_saving,
                        obscureText: _obscureConfirm,
                        textInputAction: TextInputAction.done,
                        onFieldSubmitted: (_) => _submit(),
                        decoration: InputDecoration(
                          labelText: appStringsOf(context).t('Confirm new password'),
                          prefixIcon: const Icon(Icons.lock_outline),
                          suffixIcon: IconButton(
                            tooltip: _obscureConfirm
                                ? appStringsOf(context).t('Show password')
                                : appStringsOf(context).t('Hide password'),
                            onPressed: () => setState(
                              () => _obscureConfirm = !_obscureConfirm,
                            ),
                            icon: Icon(
                              _obscureConfirm
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                            ),
                          ),
                        ),
                        validator: (v) {
                          if (v == null || v.isEmpty) {
                            return 'Confirm your new password.';
                          }
                          if (v != _newCtrl.text) {
                            return 'Passwords do not match.';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: Space.s24),
                      FilledButton(
                        onPressed: _saving ? null : _submit,
                        child: _saving
                            ? const SizedBox.square(
                                dimension: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Text('Update password'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
