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
    final isAm = AppStrings(settings.language).isAm;
    final t = Theme.of(context).textTheme;
    final c = context.colors;
    final signedIn = accessToken != null && accessToken!.isNotEmpty;

    final steps = <(String, String)>[
      (
        isAm ? 'የተቋም መረጃ' : 'Organization details',
        isAm
            ? 'የተቋሙን ስም፣ አይነት፣ ቦታ እና አገልግሎቶች ያስገቡ።'
            : 'Enter the facility name, type, location, and services.',
      ),
      (
        isAm ? 'ሰነዶች እና ፈቃድ' : 'Documents and license',
        isAm
            ? 'የአሠራር ፈቃድ እና የምዝገባ ሰርተፊኬትን ይጫኑ።'
            : 'Upload the operating license and registration certificate.',
      ),
      (
        isAm ? 'የአስተዳዳሪ ማረጋገጫ' : 'Administrator verification',
        isAm
            ? 'የሥርዓት አስተዳዳሪው ሰነዶቹን ይመረምራል እና ይረጋግጣል።'
            : 'A system administrator reviews and verifies the documents.',
      ),
      (
        isAm ? 'የተቋም አስተዳዳሪ ግብዣ' : 'Facility administrator invitation',
        isAm ? 'የጸደቀ የተቋም አስተዳዳሪ ደህንነቱ የተጠበቀ ግብዣ ይቀበላል።' : 'After approval, the authorized representative receives a secure invitation.',
      ),
    ];

    return Scaffold(
      body: SafeArea(
        top: false,
        child: MediConnectTealPage(
          header: MediConnectTealHeader(
            centerTitle: true,
            title: isAm ? 'የተቋም ምዝገባ' : 'Register your healthcare facility',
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
                  ? 'የተቋምዎን ወደ MediConnect ያምጡ'
                  : 'Bring your facility to MediConnect',
              style: t.headlineSmall,
            ),
            const SizedBox(height: Space.s8),
            Text(
              isAm
                  ? 'ሆስፒታሎች እና ክሊኒኮች እንደ ድርጅት ሊመዘገቡ ይችላሉ። ማመልከቻ ማስገባት አካውንት አይፈጥርም ወይም የአስተዳዳሪ መብት አይሰጥም፤ የተቋሙ አስተዳዳሪ ከጸደቀ በኋላ በግብዣ ይቋቋማል።'
                  : 'Hospitals and clinics can register as organizations. Submitting an application does not create an account or grant administrator access; the facility administrator account is established by invitation after approval.',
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
                      isAm
                          ? 'ወደ ማመልከቻዎቼ ይቀጥሉ'
                          : 'Continue to my applications',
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
                      isAm ? 'አዲስ የተቋም ማመልከቻ' : 'Apply for a new facility',
                    ),
                  ),
                ],
              )
            else ...[
              FilledButton(
                onPressed: onSignIn,
                child: Text(isAm ? 'ለማመልከት ይግቡ' : 'Sign in to apply'),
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
                isAm
                    ? 'የተቋም አስተዳዳሪ ግብዣን ይቀበሉ'
                    : 'Accept a facility administrator invitation',
              ),
            ),
            const SizedBox(height: Space.s16),
            Text(
              isAm
                  ? 'እርስዎ የተወከሉት ድርጅት የተፈቀደለት ወኪል መሆኑን ማረጋገጥ አለብዎት። ሰነዶችዎ የሚታዩት ለእርስዎ እና ለሥርዓት አስተዳዳሪዎች ብቻ ነው።'
                  : 'You must confirm you are authorized to represent the organization. Your documents are visible only to you and system administrators.',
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
