import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../design/animation/animated_controls.dart';
import '../../../design/animation/app_motion.dart';
import '../../../design/mediconnect_logo.dart';
import '../../../design/stitch_widgets.dart';
import '../../../design/tokens.dart';

/// Welcome screen matching Stitch `welcome_mediconnect_ethiopia/code.html`.
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({
    super.key,
    required this.onGetStarted,
    required this.onLogin,
  });

  final VoidCallback onGetStarted;
  final VoidCallback onLogin;

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<AppSettingsCubit>().state;
    final s = AppStrings(settings.language);
    final t = Theme.of(context).textTheme;
    final c = context.colors;

    return Scaffold(
      body: SafeArea(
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
                      StaggeredEntrance(
                        index: 0,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Row(
                                children: [
                                  const MediConnectLogo(
                                    size: 32,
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
                            const MediConnectThemeToggle(),
                            const SizedBox(width: Space.s4),
                            TextButton(
                              onPressed: () => context
                                  .read<AppSettingsCubit>()
                                  .toggleLanguage(),
                              child: Text(s.isAm ? 'EN' : 'አማ'),
                            ),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: Space.s24,
                        ),
                        child: StaggeredEntrance(
                          index: 1,
                          fromScale: 0.97,
                          child: StitchCard(
                            padding: const EdgeInsets.all(Space.s24),
                            borderRadius: Radii.xl,
                            child: Column(
                              children: [
                                const MediConnectLogo(
                                  size: 88,
                                  borderRadius: Radii.full,
                                ),
                                const SizedBox(height: Space.s16),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: Space.s12,
                                    vertical: Space.s4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: c.primaryContainer,
                                    borderRadius: Radii.full,
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.verified_user_outlined,
                                        size: 16,
                                        color: c.onPrimaryContainer,
                                      ),
                                      const SizedBox(width: Space.s4),
                                      Flexible(
                                        child: Text(
                                          s.isAm
                                              ? 'የተረጋገጠ የጤና አውታረ መረብ'
                                              : 'Verified Healthcare Network',
                                          style: t.labelMedium?.copyWith(
                                            color: c.onPrimaryContainer,
                                          ),
                                          textAlign: TextAlign.center,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: Space.s16),
                                Text(
                                  s.isAm
                                      ? 'በመላው ኢትዮጵያ የሚታመን የጤና እንክብካቤ በአንድ ቦታ'
                                      : 'Trusted care across Ethiopia, in one place',
                                  style: t.displaySmall,
                                  textAlign: TextAlign.center,
                                ),
                                const SizedBox(height: Space.s12),
                                Text(
                                  s.isAm
                                      ? 'የተረጋገጡ ሆስፒታሎችንና ክሊኒኮችን ያግኙ፣ ከዶክተሮች ጋር ቀጥታ ቀጠሮ ይያዙ እና በዲጂታል QR ቲኬት በቀላሉ ይግቡ።'
                                      : 'Discover verified hospitals and clinics, book appointments directly with doctors, and check in smoothly with your digital QR ticket.',
                                  style: t.bodyMedium?.copyWith(color: c.text2),
                                  textAlign: TextAlign.center,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      StaggeredEntrance(
                        index: 2,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            AnimatedButton(
                              label: s.isAm ? 'ይጀምሩ' : 'Get Started',
                              onPressed: onGetStarted,
                            ),
                            const SizedBox(height: Space.s12),
                            OutlinedButton(
                              onPressed: onLogin,
                              child: Text(s.signIn),
                            ),
                          ],
                        ),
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
