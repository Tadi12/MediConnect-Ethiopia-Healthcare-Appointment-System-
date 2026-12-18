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

  AppStrings _strings() {
    final settings = context.read<AppSettingsCubit>().state;
    return AppStrings(settings.language);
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
      final s = _strings();
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => AlertDialog(
          title: Text(
            s.pick(
              en: 'Invitation accepted',
              am: 'ግብዣው ተቀባይቷል',
              om: 'Affeerraan fudhatameera',
              ti: 'ዕድመ ተቐቢሉ',
            ),
          ),
          content: Text(
            s.pick(
              en: 'Your account is now linked to the facility. Please sign in again to refresh your session.',
              am: 'አካውንትዎ ከተቋሙ ጋር ተገናኝቷል። እባክዎን እንደገና ይግቡ።',
              om: 'Herregni keessan dhaabbata waliin walqabateera. Maaloo tamsa\'ina keessan haaromsuuf irra deebi\'aa seenaa.',
              ti: 'ኣካውንትኩም ምስ ትካል ተተኣሳሲሩ ኣሎ። በጃኹም ደጊምኩም እተዉ።',
            ),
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
              child: Text(s.t('OK')),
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
    final s = _strings();
    if (_fullName.text.trim().isEmpty ||
        _phone.text.trim().isEmpty ||
        _password.text.isEmpty) {
      showFacilityApplicationMessage(
        context,
        s.pick(
          en: 'Full name, phone, and password are required.',
          am: 'ሙሉ ስም፣ ስልክ እና የይለፍ ቃል ያስፈልጋሉ።',
          om: 'Maqaa guutuu, bilbilaa fi jechi iccitii barbaachisu.',
          ti: 'ምሉእ ስም፣ ስልክን መሕለፊ ቃልን የድልዩ።',
        ),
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
            s.pick(
              en: 'Your facility administrator account was created (${result.facilityId}). Please sign in.',
              am: 'አካውንትዎ ተፈጥሯል። እባክዎን ይግቡ።',
              om: 'Herregni bulchaa dhaabbataa keessan uumameera (${result.facilityId}). Maaloo seenaa.',
              ti: 'ኣካውንት ኣመሓዳሪ ትካል ተፈጢሩ ኣሎ (${result.facilityId})። በጃኹም እተዉ።',
            ),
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
    final s = AppStrings(settings.language);
    final t = Theme.of(context).textTheme;
    final c = context.colors;
    final signedIn = widget.accessToken != null;

    return Scaffold(
      body: SafeArea(
        top: false,
        child: MediConnectTealPage(
          header: MediConnectTealHeader(
            centerTitle: true,
            title: s.pick(
              en: 'Accept facility administrator invitation',
              am: 'የአስተዳዳሪ ግብዣን ይቀበሉ',
              om: 'Affeerraa bulchaa dhaabbataa fudhadhu',
              ti: 'ዕድመ ኣመሓዳሪ ትካል ተቐበሉ',
            ),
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
              s.pick(
                en: 'Enter the invitation code sent for your facility.',
                am: 'ከተቋምዎ የተላከልዎትን የግብዣ ኮድ ያስገቡ።',
                om: 'Koodii affeerraa dhaabbata keessaniif ergame galchaa.',
                ti: 'ንትካልኩም ዝተላእከ ኮድ ዕድመ ኣእትዉ።',
              ),
              style: t.bodyMedium?.copyWith(color: c.text2),
            ),
            const SizedBox(height: Space.s16),
            TextField(
              controller: _token,
              decoration: InputDecoration(
                labelText: s.pick(
                  en: 'Invitation code',
                  am: 'የግብዣ ኮድ',
                  om: 'Koodii affeerraa',
                  ti: 'ኮድ ዕድመ',
                ),
              ),
            ),
            const SizedBox(height: Space.s12),
            FilledButton(
              onPressed: _busy ? null : _verify,
              child: Text(
                s.pick(
                  en: 'Verify code',
                  am: 'ኮዱን ያረጋግጡ',
                  om: 'Koodii mirkaneessi',
                  ti: 'ኮድ ኣረጋግጽ',
                ),
              ),
            ),
            if (_preview != null) ...[
              const SizedBox(height: Space.s16),
              StitchCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    FacilityApplicationKeyValueRow(
                      label: s.pick(
                        en: 'Invited email',
                        am: 'የተፈልጋል',
                        om: 'Imeelii affeerame',
                        ti: 'ዝተዓደመ ኢመይል',
                      ),
                      value: _preview!.invitedEmail,
                    ),
                    FacilityApplicationKeyValueRow(
                      label: s.pick(
                        en: 'Expires',
                        am: 'የሚያበቃበት',
                        om: 'Yeroon isaa kan xumuramu',
                        ti: 'ዘብቅዓሉ',
                      ),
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
                    s.pick(
                      en: 'Accept with my account',
                      am: 'በዚህ አካውንት ይቀበሉ',
                      om: 'Herrega kootiin fudhadhu',
                      ti: 'ብኣካውንተይ ተቐበል',
                    ),
                  ),
                )
              else ...[
                TextField(
                  controller: _fullName,
                  decoration: InputDecoration(
                    labelText: s.t('Full name'),
                  ),
                ),
                const SizedBox(height: Space.s12),
                TextField(
                  controller: _phone,
                  keyboardType: TextInputType.phone,
                  decoration: InputDecoration(
                    labelText: s.t('Phone number'),
                  ),
                ),
                const SizedBox(height: Space.s12),
                TextField(
                  controller: _password,
                  obscureText: true,
                  decoration: InputDecoration(
                    labelText: s.t('Password'),
                  ),
                ),
                const SizedBox(height: Space.s16),
                FilledButton(
                  onPressed: _busy ? null : _acceptSignup,
                  child: Text(
                    s.pick(
                      en: 'Create account and accept invitation',
                      am: 'አካውንት ይፍጠሩ እና ግብዣውን ይቀበሉ',
                      om: 'Herrega uumiitii affeerraa fudhadhu',
                      ti: 'ኣካውንት ፍጠርን ዕድመ ተቐበልን',
                    ),
                  ),
                ),
                const SizedBox(height: Space.s8),
                Text(
                  s.pick(
                    en: 'If you already have an account, sign in first, then accept the invitation.',
                    am: 'አካውንት ካለዎት፣ መግቢያውን ከመጠቀምዎ በፊት ይግቡ።',
                    om: 'Yoo duraan herrega qabaattan, jalqaba seenaatii affeerraa fudhadhaa.',
                    ti: 'ቅድሚ ሕጂ ኣካውንት እንተለኩም መጀመርታ እተዉ እሞ ድሕሪኡ ዕድመ ተቐበሉ።',
                  ),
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
