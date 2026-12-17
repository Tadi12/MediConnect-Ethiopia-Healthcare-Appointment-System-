import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/utils/error_message.dart';
import '../../../design/stitch_widgets.dart';
import '../../../design/tokens.dart';
import '../../auth/presentation/auth_bloc.dart';
import '../data/facility_application_api_client.dart';
import '../domain/facility_application.dart';
import 'facility_application_widgets.dart';

class InvitationAcceptanceScreen extends StatefulWidget {
  const InvitationAcceptanceScreen({
    super.key,
    required this.gateway,
    this.accessToken,
  });

  final FacilityApplicationGateway gateway;
  final String? accessToken;

  @override
  State<InvitationAcceptanceScreen> createState() =>
      _InvitationAcceptanceScreenState();
}

class _InvitationAcceptanceScreenState
    extends State<InvitationAcceptanceScreen> {
  final _token = TextEditingController();
  final _fullName = TextEditingController();
  final _phone = TextEditingController();
  final _password = TextEditingController();
  FacilityInvitationPreview? _preview;
  bool _busy = false;

  @override
  void dispose() {
    _token.dispose();
    _fullName.dispose();
    _phone.dispose();
    _password.dispose();
    super.dispose();
  }

  bool _isAm() {
    final settings = context.read<AppSettingsCubit>().state;
    return AppStrings(settings.language).isAm;
  }

  Future<void> _verify() async {
    final token = _token.text.trim();
    if (token.isEmpty) return;
    setState(() => _busy = true);
    try {
      final preview = await widget.gateway.verifyInvitationToken(token: token);
      if (!mounted) return;
      setState(() {
        _preview = preview;
        _busy = false;
      });
    } catch (e) {
      if (mounted) setState(() => _busy = false);
      if (mounted) {
        showFacilityApplicationMessage(context, errorMessageOf(e));
      }
    }
  }

  Future<void> _acceptLinked() async {
    setState(() => _busy = true);
    try {
      await widget.gateway.acceptInvitation(
        accessToken: widget.accessToken,
        token: _token.text.trim(),
      );
      if (!mounted) return;
      setState(() => _busy = false);
      final isAm = _isAm();
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => AlertDialog(
          title: Text(isAm ? 'ግብዣው ተቀባይቷል' : 'Invitation accepted'),
          content: Text(
            isAm ? 'አካውንትዎ ከተቋሙ ጋር ተገናኝቷል። እባክዎን እንደገና ይግቡ።' : 'Your account is now linked to the facility. Please sign in again to refresh your session.',
          ),
          actions: [
            FilledButton(
              onPressed: () {
                Navigator.of(dialogContext).pop();
                try {
                  context.read<AuthBloc>().add(const AuthLogoutRequested());
                } catch (_) {}
                Navigator.of(context).pop();
              },
              child: Text(isAm ? 'እሺ' : 'OK'),
            ),
          ],
        ),
      );
    } catch (e) {
      if (mounted) setState(() => _busy = false);
      if (mounted) {
        showFacilityApplicationMessage(context, errorMessageOf(e));
      }
    }
  }

  Future<void> _acceptSignup() async {
    final isAm = _isAm();
    if (_fullName.text.trim().isEmpty ||
        _phone.text.trim().isEmpty ||
        _password.text.isEmpty) {
      showFacilityApplicationMessage(
        context,
        isAm
            ? 'ሙሉ ስም፣ ስልክ እና የይለፍ ቃል ያስፈልጋሉ።'
            : 'Full name, phone, and password are required.',
      );
      return;
    }
    setState(() => _busy = true);
    try {
      final result = await widget.gateway.acceptInvitation(
        token: _token.text.trim(),
        fullName: _fullName.text.trim(),
        phone: _phone.text.trim(),
        password: _password.text,
      );
      if (!mounted) return;
      setState(() => _busy = false);
      final email = _preview?.invitedEmail;
      if (email != null) {
        try {
          context.read<AuthBloc>().add(
            AuthLoginRequested(identifier: email, password: _password.text),
          );
        } catch (_) {
          showFacilityApplicationMessage(
            context,
            isAm
                ? 'አካውንትዎ ተፈጥሯል። እባክዎን ይግቡ።'
                : 'Your facility administrator account was created (${result.facilityId}). Please sign in.',
          );
        }
      }
    } catch (e) {
      if (mounted) setState(() => _busy = false);
      if (mounted) {
        showFacilityApplicationMessage(context, errorMessageOf(e));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<AppSettingsCubit>().state;
    final isAm = AppStrings(settings.language).isAm;
    final t = Theme.of(context).textTheme;
    final c = context.colors;
    final signedIn = widget.accessToken != null;

    return Scaffold(
      body: SafeArea(
        top: false,
        child: MediConnectTealPage(
          header: MediConnectTealHeader(
            centerTitle: true,
            title: isAm
                ? 'የአስተዳዳሪ ግብዣን ይቀበሉ'
                : 'Accept facility administrator invitation',
            onBack: () => Navigator.of(context).maybePop(),
          ),
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  Space.s16,
                  Space.s20,
                  Space.s16,
                  Space.s32,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
            Text(
              isAm
                  ? 'ከተቋምዎ የተላከልዎትን የግብዣ ኮድ ያስገቡ።'
                  : 'Enter the invitation code sent for your facility.',
              style: t.bodyMedium?.copyWith(color: c.text2),
            ),
            const SizedBox(height: Space.s16),
            TextField(
              controller: _token,
              decoration: InputDecoration(
                labelText: isAm ? 'የግብዣ ኮድ' : 'Invitation code',
              ),
            ),
            const SizedBox(height: Space.s12),
            FilledButton(
              onPressed: _busy ? null : _verify,
              child: Text(isAm ? 'ኮዱን ያረጋግጡ' : 'Verify code'),
            ),
            if (_preview != null) ...[
              const SizedBox(height: Space.s16),
              StitchCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    FacilityApplicationKeyValueRow(
                      label: isAm ? 'የተፈልጋል' : 'Invited email',
                      value: _preview!.invitedEmail,
                    ),
                    FacilityApplicationKeyValueRow(
                      label: isAm ? 'የሚያበቃበት' : 'Expires',
                      value: facilityApplicationDateLabel(_preview!.expiresAt),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: Space.s16),
              if (signedIn)
                FilledButton(
                  onPressed: _busy ? null : _acceptLinked,
                  child: Text(
                    isAm ? 'በዚህ አካውንት ይቀበሉ' : 'Accept with my account',
                  ),
                )
              else ...[
                TextField(
                  controller: _fullName,
                  decoration: InputDecoration(
                    labelText: isAm ? 'ሙሉ ስም' : 'Full name',
                  ),
                ),
                const SizedBox(height: Space.s12),
                TextField(
                  controller: _phone,
                  keyboardType: TextInputType.phone,
                  decoration: InputDecoration(
                    labelText: isAm ? 'ስልክ ቁጥር' : 'Phone number',
                  ),
                ),
                const SizedBox(height: Space.s12),
                TextField(
                  controller: _password,
                  obscureText: true,
                  decoration: InputDecoration(
                    labelText: isAm ? 'የይለፍ ቃል' : 'Password',
                  ),
                ),
                const SizedBox(height: Space.s16),
                FilledButton(
                  onPressed: _busy ? null : _acceptSignup,
                  child: Text(
                    isAm
                        ? 'አካውንት ይፍጠሩ እና ግብዣውን ይቀበሉ'
                        : 'Create account and accept invitation',
                  ),
                ),
                const SizedBox(height: Space.s8),
                Text(
                  isAm ? 'አካውንት ካለዎት፣ መግቢያውን ከመጠቀምዎ በፊት ይግቡ።' : 'If you already have an account, sign in first, then accept the invitation.',
                  style: t.bodySmall?.copyWith(color: c.text3),
                ),
              ],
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
