import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../design/stitch_widgets.dart';
import '../../../design/tokens.dart';
import '../data/facility_application_api_client.dart';
import 'applicant_applications_screen.dart';
import 'facility_registration_screen.dart';
import 'invitation_acceptance_screen.dart';

/// Public entry point for the organizational facility registration workflow.
class FacilityRegistrationLandingScreen extends StatelessWidget {
  const FacilityRegistrationLandingScreen({
    super.key,
    this.accessToken,
    this.gateway,
    this.onSignIn,
    this.onCreateAccount,
  });

  final String? accessToken;
  final FacilityApplicationGateway? gateway;
  final VoidCallback? onSignIn;
  final VoidCallback? onCreateAccount;

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<AppSettingsCubit>().state;
    final s = AppStrings(settings.language);
    final t = Theme.of(context).textTheme;
    final c = context.colors;
    final signedIn = accessToken != null && accessToken!.isNotEmpty;

    final steps = <(String, String)>[
      (
        s.pick(
          en: 'Organization details',
          am: 'የተቋም መረጃ',
          om: 'Odeeffannoo dhaabbataa',
          ti: 'ዝርዝር ትካል',
        ),
        s.pick(
          en: 'Enter the facility name, type, location, and services.',
          am: 'የተቋሙን ስም፣ አይነት፣ ቦታ እና አገልግሎቶች ያስገቡ።',
          om: 'Maqaa, gosa, bakka fi tajaajiloota dhaabbataa galchaa.',
          ti: 'ስም፣ ዓይነት፣ ቦታን ኣገልግሎታትን ትካል ኣእትዉ።',
        ),
      ),
      (
        s.pick(
          en: 'Documents and license',
          am: 'ሰነዶች እና ፈቃድ',
          om: 'Sanadootaa fi hayyama',
          ti: 'ሰነዳትን ፍቓድን',
        ),
        s.pick(
          en: 'Upload the operating license and registration certificate.',
          am: 'የአሠራር ፈቃድ እና የምዝገባ ሰርተፊኬትን ይጫኑ።',
          om: 'Hayyama hojii fi waraqaa ragaa galmee olkaa\'aa.',
          ti: 'ፍቓድ ስራሕን ምስክር ወረቐት ምዝገባን ጽዓኑ።',
        ),
      ),
      (
        s.pick(
          en: 'Administrator verification',
          am: 'የአስተዳዳሪ ማረጋገጫ',
          om: 'Mirkaneessa bulchaa',
          ti: 'ምርግጋጽ ኣመሓዳሪ',
        ),
        s.pick(
          en: 'A system administrator reviews and verifies the documents.',
          am: 'የሥርዓት አስተዳዳሪው ሰነዶቹን ይመረምራል እና ይረጋግጣል።',
          om: 'Bulchaan sirnaa sanadoota gamaaggamee mirkaneessa.',
          ti: 'ኣመሓዳሪ ስርዓት ሰነዳት ይግምግምን የረጋግጽን።',
        ),
      ),
      (
        s.pick(
          en: 'Facility administrator invitation',
          am: 'የተቋም አስተዳዳሪ ግብዣ',
          om: 'Affeerraa bulchaa dhaabbataa',
          ti: 'ዕድመ ኣመሓዳሪ ትካል',
        ),
        s.pick(
          en: 'After approval, the authorized representative receives a secure invitation.',
          am: 'የጸደቀ የተቋም አስተዳዳሪ ደህንነቱ የተጠበቀ ግብዣ ይቀበላል።',
          om: 'Erga mirkanaa\'ee booda bakka bu\'aan hayyamame affeerraa nageenya qabu argata.',
          ti: 'ምስ ጸደቐ ፍቓድ ዘለዎ ወኪል ውሑስ ዕድመ ይቕበል።',
        ),
      ),
    ];

    return Scaffold(
      body: SafeArea(
        top: false,
        child: MediConnectTealPage(
          header: MediConnectTealHeader(
            centerTitle: true,
            title: s.pick(
              en: 'Register your healthcare facility',
              am: 'የተቋም ምዝገባ',
              om: 'Dhaabbata fayyaa keessan galmeessaa',
              ti: 'ትካል ጥዕናኹም መዝግቡ',
            ),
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
                en: 'Bring your facility to MediConnect',
                am: 'የተቋምዎን ወደ MediConnect ያምጡ',
                om: 'Dhaabbata keessan gara MediConnect fidaa',
                ti: 'ትካልኩም ናብ MediConnect ኣምጽኡ',
              ),
              style: t.headlineSmall,
            ),
            const SizedBox(height: Space.s8),
            Text(
              s.pick(
                en: 'Hospitals and clinics can register as organizations. Submitting an application does not create an account or grant administrator access; the facility administrator account is established by invitation after approval.',
                am: 'ሆስፒታሎች እና ክሊኒኮች እንደ ድርጅት ሊመዘገቡ ይችላሉ። ማመልከቻ ማስገባት አካውንት አይፈጥርም ወይም የአስተዳዳሪ መብት አይሰጥም፤ የተቋሙ አስተዳዳሪ ከጸደቀ በኋላ በግብዣ ይቋቋማል።',
                om: 'Hospitaalonnii fi kilinikoonni akka dhaabbataatti galmaa\'uu danda\'u. Iyyannoo galchuun herrega hin uumu ykn mirga bulchaa hin kennu; herregni bulchaa dhaabbataa erga mirkanaa\'ee booda affeerraadhaan hundeeffama.',
                ti: 'ሆስፒታላትን ክሊኒካትን ከም ትካል ክምዝገቡ ይኽእሉ። መመልከቻ ምእታው ኣካውንት ኣይፈጥርን ወይ መሰል ኣመሓዳሪ ኣይህብን፤ ኣካውንት ኣመሓዳሪ ትካል ምስ ጸደቐ ብዕድመ ይምስረት።',
              ),
              style: t.bodyMedium?.copyWith(color: c.text2),
            ),
            const SizedBox(height: Space.s16),
            for (var i = 0; i < steps.length; i++) ...[
              StitchCard(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${i + 1}',
                      style: t.titleMedium?.copyWith(
                        color: c.brand,
                        fontFeatures: AppType.tabular,
                      ),
                    ),
                    const SizedBox(width: Space.s12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(steps[i].$1, style: t.titleSmall),
                          const SizedBox(height: Space.s4),
                          Text(
                            steps[i].$2,
                            style: t.bodySmall?.copyWith(color: c.text2),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (i < steps.length - 1) const SizedBox(height: Space.s8),
            ],
            const SizedBox(height: Space.s24),
            if (signedIn)
              Column(
                children: [
                  FilledButton(
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => ApplicantApplicationsScreen(
                            accessToken: accessToken!,
                            gateway: gateway ?? FacilityApplicationApiClient(),
                          ),
                        ),
                      );
                    },
                    child: Text(
                      s.pick(
                        en: 'Continue to my applications',
                        am: 'ወደ ማመልከቻዎቼ ይቀጥሉ',
                        om: 'Gara iyyannoowwan kootti itti fufi',
                        ti: 'ናብ መመልከቻታተይ ቀጽል',
                      ),
                    ),
                  ),
                  const SizedBox(height: Space.s12),
                  OutlinedButton(
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => FacilityRegistrationScreen(
                            accessToken: accessToken!,
                            gateway: gateway ?? FacilityApplicationApiClient(),
                          ),
                        ),
                      );
                    },
                    child: Text(
                      s.pick(
                        en: 'Apply for a new facility',
                        am: 'አዲስ የተቋም ማመልከቻ',
                        om: 'Dhaabbata haaraaf iyyadhu',
                        ti: 'ንሓድሽ ትካል ኣመልክቱ',
                      ),
                    ),
                  ),
                ],
              )
            else ...[
              FilledButton(
                onPressed: onSignIn,
                child: Text(
                  s.pick(
                    en: 'Sign in to apply',
                    am: 'ለማመልከት ይግቡ',
                    om: 'Iyyachuuf seeni',
                    ti: 'ንምምልካት እተዉ',
                  ),
                ),
              ),
            ],
            const SizedBox(height: Space.s8),
            TextButton(
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => InvitationAcceptanceScreen(
                      gateway: gateway ?? FacilityApplicationApiClient(),
                      accessToken: accessToken,
                    ),
                  ),
                );
              },
              child: Text(
                s.pick(
                  en: 'Accept a facility administrator invitation',
                  am: 'የተቋም አስተዳዳሪ ግብዣን ይቀበሉ',
                  om: 'Affeerraa bulchaa dhaabbataa fudhadhu',
                  ti: 'ዕድመ ኣመሓዳሪ ትካል ተቐበሉ',
                ),
              ),
            ),
            const SizedBox(height: Space.s16),
            Text(
              s.pick(
                en: 'You must confirm you are authorized to represent the organization. Your documents are visible only to you and system administrators.',
                am: 'እርስዎ የተወከሉት ድርጅት የተፈቀደለት ወኪል መሆኑን ማረጋገጥ አለብዎት። ሰነዶችዎ የሚታዩት ለእርስዎ እና ለሥርዓት አስተዳዳሪዎች ብቻ ነው።',
                om: 'Dhaabbata bakka bu\'uuf aangoo qabaachuu keessan mirkaneessuu qabdu. Sanadoonni keessan isinii fi bulchitoota sirnaaf qofa mul\'atu.',
                ti: 'ንትካል ክትውክሉ ፍቓድ ከምዘለኩም ከተረጋግጹ ኣለኩም። ሰነዳትኩም ንዓኹምን ንኣመሓደርቲ ስርዓትን ጥራይ ይረኣዩ።',
              ),
              style: t.bodySmall?.copyWith(color: c.text3),
            ),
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
