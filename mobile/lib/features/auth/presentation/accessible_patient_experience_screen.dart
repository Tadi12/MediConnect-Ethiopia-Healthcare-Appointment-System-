import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../design/stitch_widgets.dart';
import '../../../design/tokens.dart';

const _journeySteps = <String>[
  'Home',
  'Hospital search',
  'Doctor search',
  'Hospital details',
  'Doctor profile',
  'Booking',
  'Confirmation',
  'History',
  'Notifications',
  'QR ticket',
];

const _announcement =
    'Upcoming appointment: Dr. Dawit Tadesse, Cardiology at Black Lion '
    'Hospital, Thursday Dec 11 at 9:30 AM. Status: Confirmed. Double tap to '
    'view QR ticket.';

const _guarantees = <String>[
  'Every control is at least 56 dp, with generous spacing between targets.',
  'Borders and text meet 7:1+ contrast in the high contrast appearances.',
  'Appointment status always includes a written label, never color alone.',
  'Form errors are descriptive and announced next to the field.',
];

/// Screen E — a patient-facing walkthrough of the accessible journey, with a
/// screen-reader announcement example and a one-tap way to enable accessible
/// mode across the whole app.
class AccessiblePatientExperienceScreen extends StatelessWidget {
  const AccessiblePatientExperienceScreen({super.key});

  void _enableAccessibleMode(BuildContext context) {
    context.read<AppSettingsCubit>()
      ..setLargeTouchTargets(true)
      ..setReduceAnimations(true)
      ..setContrastMode(ContrastMode.highContrastLight);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Accessible mode enabled: high contrast, 56 dp targets, and '
          'reduced motion. Fine-tune any option in Accessibility Settings.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<AppSettingsCubit>().state;
    final s = AppStrings(settings.language);
    final t = Theme.of(context).textTheme;
    final c = context.colors;
    final accessibleModeOn =
        settings.largeTouchTargets &&
        settings.reduceAnimations &&
        settings.contrastMode != ContrastMode.standard;

    return Scaffold(
      body: SafeArea(
        top: false,
        child: MediConnectTealPage(
          header: MediConnectTealHeader(
            centerTitle: true,
            title: 'Accessible Patient Experience',
            onBack: () => Navigator.of(context).maybePop(),
            backTooltip: s.t('Back to Accessibility Settings'),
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
                    Semantics(
                      container: true,
                      label:
                          'Accessible journey. High contrast and large touch targets '
                          'are applied to every step of the patient journey.',
                      child: StitchCard(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            ExcludeSemantics(
                              child: Container(
                                width: 44,
                                height: 44,
                                decoration: BoxDecoration(
                                  color: c.primaryContainer,
                                  borderRadius: Radii.md,
                                ),
                                child: Icon(
                                  Icons.accessibility_new,
                                  color: c.onPrimaryContainer,
                                ),
                              ),
                            ),
                            const SizedBox(width: Space.s12),
                            Expanded(
                              child: ExcludeSemantics(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Accessible journey',
                                      style: t.titleSmall,
                                    ),
                                    const SizedBox(height: Space.s4),
                                    Text(
                                      'The same ten steps, with high contrast, larger '
                                      'targets, and spoken guidance available '
                                      'throughout.',
                                      style: t.bodyMedium?.copyWith(
                                        color: c.text2,
                                      ),
                                    ),
                                    const SizedBox(height: Space.s8),
                                    Wrap(
                                      spacing: Space.s8,
                                      runSpacing: Space.s4,
                                      children: [
                                        StitchStatusBadge(
                                          label: s.t('High contrast'),
                                          tone: StitchBadgeTone.info,
                                        ),
                                        StitchStatusBadge(
                                          label: s.t('56 dp targets'),
                                          tone: StitchBadgeTone.info,
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: Space.s20),
                    Text(
                      'Journey overview',
                      style: t.labelLarge?.copyWith(color: c.text2),
                    ),
                    const SizedBox(height: Space.s8),
                    StitchCard(
                      child: Wrap(
                        spacing: Space.s8,
                        runSpacing: Space.s8,
                        children: [
                          for (var i = 0; i < _journeySteps.length; i++)
                            _JourneyStep(
                              number: i + 1,
                              label: _journeySteps[i],
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: Space.s20),
                    Text(
                      'Screen reader announcement',
                      style: t.labelLarge?.copyWith(color: c.text2),
                    ),
                    const SizedBox(height: Space.s8),
                    Semantics(
                      container: true,
                      liveRegion: true,
                      label:
                          'Example screen reader announcement. $_announcement',
                      child: ExcludeSemantics(
                        child: StitchCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    Icons.record_voice_over_outlined,
                                    size: 20,
                                    color: c.text2,
                                  ),
                                  const SizedBox(width: Space.s8),
                                  Expanded(
                                    child: Text(
                                      'TalkBack and VoiceOver',
                                      style: t.titleSmall,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: Space.s12),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(Space.s16),
                                decoration: BoxDecoration(
                                  color: c.surface2,
                                  borderRadius: Radii.md,
                                ),
                                child: Text(
                                  '"$_announcement"',
                                  style: t.bodyMedium?.copyWith(color: c.text1),
                                ),
                              ),
                              const SizedBox(height: Space.s12),
                              Text(
                                'Announcements name the appointment, place, time, and '
                                'status in words so nothing depends on color or '
                                'icons alone.',
                                style: t.bodySmall?.copyWith(color: c.text2),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: Space.s20),
                    Text(
                      'Patient home, accessible',
                      style: t.labelLarge?.copyWith(color: c.text2),
                    ),
                    const SizedBox(height: Space.s8),
                    StitchCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Wrap(
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: Space.s8,
                            runSpacing: Space.s8,
                            children: [
                              Text('Patient home', style: t.titleMedium),
                              StitchStatusBadge(
                                label: s.t('Confirmed'),
                                tone: StitchBadgeTone.success,
                              ),
                            ],
                          ),
                          const SizedBox(height: Space.s16),
                          Text('Dr. Dawit Tadesse', style: t.titleSmall),
                          const SizedBox(height: Space.s4),
                          Text(
                            'Cardiology · Black Lion Hospital\n'
                            'Thu, Dec 11 · 09:30 AM',
                            style: t.bodyMedium?.copyWith(color: c.text2),
                          ),
                          const SizedBox(height: Space.s16),
                          FilledButton.icon(
                            onPressed: () => ScaffoldMessenger.of(context)
                                .showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'QR ticket opens from the appointment.',
                                    ),
                                  ),
                                ),
                            style: FilledButton.styleFrom(
                              minimumSize: const Size.fromHeight(56),
                            ),
                            icon: const Icon(Icons.qr_code_2),
                            label: const Text('View QR ticket'),
                          ),
                          const SizedBox(height: Space.s8),
                          _JourneyLink(
                            icon: Icons.local_hospital_outlined,
                            label: s.t('Find hospitals (accessible list)'),
                            onTap: () => Navigator.of(context).maybePop(),
                          ),
                          const Divider(height: 1),
                          _JourneyLink(
                            icon: Icons.medical_services_outlined,
                            label: s.t('Search doctors by specialty'),
                            onTap: () => Navigator.of(context).maybePop(),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: Space.s20),
                    Text(
                      'Built-in accessibility guarantees',
                      style: t.labelLarge?.copyWith(color: c.text2),
                    ),
                    const SizedBox(height: Space.s8),
                    StitchCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (var i = 0; i < _guarantees.length; i++) ...[
                            if (i > 0) const SizedBox(height: Space.s12),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                ExcludeSemantics(
                                  child: Icon(
                                    Icons.check_circle_outline,
                                    size: 20,
                                    color: c.success,
                                  ),
                                ),
                                const SizedBox(width: Space.s8),
                                Expanded(
                                  child: Text(
                                    _guarantees[i],
                                    style: t.bodyMedium,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: Space.s24),
                    FilledButton.icon(
                      onPressed: accessibleModeOn
                          ? null
                          : () => _enableAccessibleMode(context),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(56),
                      ),
                      icon: Icon(
                        accessibleModeOn
                            ? Icons.check
                            : Icons.accessibility_new,
                      ),
                      label: Text(
                        accessibleModeOn
                            ? 'Accessible mode is on'
                            : 'Enable accessible mode app-wide',
                      ),
                    ),
                    const SizedBox(height: Space.s8),
                    Text(
                      'You can adjust high contrast, text size, touch targets, and '
                      'motion at any time in Accessibility Settings.',
                      textAlign: TextAlign.center,
                      style: t.bodySmall?.copyWith(color: c.text2),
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

class _JourneyStep extends StatelessWidget {
  const _JourneyStep({required this.number, required this.label});

  final int number;
  final String label;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;

    return Semantics(
      container: true,
      label: 'Step $number: $label',
      child: ExcludeSemantics(
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: Space.s12,
            vertical: Space.s8,
          ),
          decoration: BoxDecoration(
            color: c.surface2,
            borderRadius: Radii.full,
            border: Border.all(color: c.borderSubtle),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 24,
                height: 24,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: c.surface1,
                  shape: BoxShape.circle,
                  border: Border.all(color: c.borderStrong),
                ),
                child: Text(
                  '$number',
                  style: t.labelSmall?.copyWith(color: c.text1),
                ),
              ),
              const SizedBox(width: Space.s8),
              Flexible(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 240),
                  child: Text(
                    label,
                    style: t.labelMedium?.copyWith(color: c.text1),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _JourneyLink extends StatelessWidget {
  const _JourneyLink({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;

    return Semantics(
      button: true,
      label: label,
      child: InkWell(
        onTap: onTap,
        borderRadius: Radii.md,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: Space.s8),
            child: Row(
              children: [
                Icon(icon, size: 20, color: c.text2),
                const SizedBox(width: Space.s12),
                Expanded(
                  child: Text(
                    label,
                    style: t.bodyLarge?.copyWith(color: c.text1),
                  ),
                ),
                const SizedBox(width: Space.s8),
                Icon(Icons.chevron_right, size: 20, color: c.text3),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
