import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../design/mediconnect_logo.dart';
import '../../../design/stitch_widgets.dart';
import '../../../design/tokens.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({
    super.key,
    required this.onGetStarted,
    required this.onLogin,
    this.onRegisterFacility,
  });

  final VoidCallback onGetStarted;
  final VoidCallback onLogin;
  final VoidCallback? onRegisterFacility;

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<AppSettingsCubit>().state;
    final s = AppStrings(settings.language);
    final t = Theme.of(context).textTheme;

    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            'assets/images/welcome_bg.jpg',
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => Container(color: const Color(0xFFF5F8FC)),
          ),
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0x660D3B82), Color(0xCC0D3B82)],
              ),
            ),
          ),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                return SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: Space.s16,
                    vertical: Space.s24,
                  ),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: 448,
                        minHeight: (constraints.maxHeight - Space.s48).clamp(
                          0.0,
                          double.infinity,
                        ),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                         children: [
                           Row(
                             mainAxisAlignment: MainAxisAlignment.spaceBetween,
                             children: [
                               Expanded(
                                 child: Row(
                                   mainAxisSize: MainAxisSize.min,
                                   children: [
                                     const MediConnectLogo(
                                       size: 32,
                                       borderRadius: Radii.full,
                                     ),
                                     const SizedBox(width: Space.s8),
                                     Flexible(
                                       child: FitText(
                                         'MediConnect',
                                         style: t.titleSmall?.copyWith(color: Colors.white),
                                       ),
                                     ),
                                   ],
                                 ),
                               ),
                               Row(
                                 mainAxisSize: MainAxisSize.min,
                                 children: [
                                   const MediConnectThemeToggle(),
                                   const SizedBox(width: Space.s4),
                                   DropdownButton<AppLanguage>(
                                     isDense: true,
                                     value: s.lang,
                                     items: [
                                        DropdownMenuItem(
                                          value: AppLanguage.en,
                                          child: ConstrainedBox(
                                            constraints: const BoxConstraints(maxWidth: 70),
                                            child: Text('EN', style: const TextStyle(fontSize: 14)),
                                          ),
                                        ),
                                        DropdownMenuItem(
                                          value: AppLanguage.am,
                                          child: ConstrainedBox(
                                            constraints: const BoxConstraints(maxWidth: 70),
                                            child: Text('አማ', style: const TextStyle(fontSize: 14)),
                                          ),
                                        ),
                                        DropdownMenuItem(
                                          value: AppLanguage.om,
                                          child: ConstrainedBox(
                                            constraints: const BoxConstraints(maxWidth: 70),
                                            child: Text('ኦሮ', style: const TextStyle(fontSize: 14)),
                                          ),
                                        ),
                                        DropdownMenuItem(
                                          value: AppLanguage.ti,
                                          child: ConstrainedBox(
                                            constraints: const BoxConstraints(maxWidth: 70),
                                            child: Text('ትግ', style: const TextStyle(fontSize: 14)),
                                          ),
                                        ),
                                     ],
                                     onChanged: (value) {
                                       if (value != null) {
                                         context
                                             .read<AppSettingsCubit>()
                                             .setLanguage(value);
                                       }
                                     },
                                   ),
                                 ],
                               ),
                             ],
                           ),
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: Space.s24,
                            ),
                            child: StitchCard(
                              color: Colors.transparent,
                              borderColor: Colors.transparent,
                              padding: const EdgeInsets.all(Space.s24),
                              borderRadius: Radii.xl,
                              child: Column(
                                children: [
                                  const MediConnectLogo(
                                    size: 88,
                                    borderRadius: Radii.full,
                                  ),
                                  const SizedBox(height: Space.s16),
                                  Text(
                                    s.isAm ? 'በመላው ኢትዮጵያ የሚታመን የጤና እንክብካቤ በአንድ ቦታ' : 'Trusted care across Ethiopia, in one place',
                                    style: t.displaySmall?.copyWith(color: Colors.white),
                                    textAlign: TextAlign.center,
                                  ),
                                  const SizedBox(height: Space.s12),
                                  Text(
                                    s.isAm
                                        ? 'የተረጋገጡ ሆስፒታሎችንና ክሊኒኮችን ያግኙ፣ ከዶክተሮች ጋር ቀጥታ ቀጠሮ ይያዙ እና በዲጂታል QR ቲኬት በቀላሉ ይግቡ።'
                                        : 'Discover verified hospitals and clinics, book appointments directly with doctors, and check in smoothly with your digital QR ticket.',
                                    style: t.bodyMedium?.copyWith(color: Colors.white),
                                    textAlign: TextAlign.center,
                                  ),
                                ],
                              ),
                            ),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              FilledButton(
                                onPressed: onGetStarted,
                                child: Text(s.isAm ? 'ይጀምሩ' : 'Get Started'),
                              ),
                              const SizedBox(height: Space.s12),
                              OutlinedButton(
                                onPressed: onLogin,
                                child: Text(s.signIn),
                              ),
                              if (onRegisterFacility != null) ...[
                                const SizedBox(height: Space.s12),
                                TextButton(
                                  onPressed: onRegisterFacility,
                                  child: Text(
                                    s.isAm
                                        ? 'የጤና ተቋም ይመዝግቡ'
                                        : 'Register a healthcare facility',
                                    style: const TextStyle(color: Colors.white),
                                  ),
                                ),
                              ],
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
        ],
      ),
    );
  }
}
