import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/l10n/app_strings.dart';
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
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 448),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: Space.s16,
                vertical: Space.s24,
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          const MediConnectLogo(
                            size: 32,
                            borderRadius: Radii.full,
                          ),
                          const SizedBox(width: Space.s8),
                          Text(s.appTitle, style: t.titleSmall),
                        ],
                      ),
                      TextButton(
                        onPressed: () =>
                            context.read<AppSettingsCubit>().toggleLanguage(),
                        child: Text(s.isAm ? 'EN' : 'አማ'),
                      ),
                    ],
                  ),
                  Column(
                    children: [
                      StitchCard(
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
                                  Text(
                                    'Verified Healthcare Network',
                                    style: t.labelMedium?.copyWith(
                                      color: c.onPrimaryContainer,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: Space.s16),
                            Text(
                              'Trusted care across Ethiopia, in one place',
                              style: t.displaySmall,
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: Space.s12),
                            Text(
                              'Discover verified hospitals and clinics, book appointments directly with doctors, and check in smoothly with your digital QR ticket.',
                              style: t.bodyMedium?.copyWith(color: c.text2),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      FilledButton(
                        onPressed: onGetStarted,
                        child: const Text('Get Started'),
                      ),
                      const SizedBox(height: Space.s12),
                      OutlinedButton(
                        onPressed: onLogin,
                        child: Text(s.signIn),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
