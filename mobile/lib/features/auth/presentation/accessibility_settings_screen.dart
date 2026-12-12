import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../design/animation/app_motion.dart';
import '../../../design/stitch_widgets.dart';
import '../../../design/tokens.dart';
import 'accessible_patient_experience_screen.dart';
import 'high_contrast_settings_screen.dart';
import 'text_size_settings_screen.dart';
import 'voice_assistance_screen.dart';

/// Accessibility controls for patients and staff using MediConnect.
class AccessibilitySettingsScreen extends StatelessWidget {
  const AccessibilitySettingsScreen({super.key});

  void _reset(BuildContext context) {
    context.read<AppSettingsCubit>().resetAccessibilitySettings();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Accessibility settings reset.')),
    );
  }

  String _scaleLabel(double scale) => switch (scale) {
    <= 0.9 => 'Small (85%)',
    >= 1.35 => 'Extra-Large (140%)',
    >= 1.1 => 'Large (120%)',
    _ => 'Normal (100%)',
  };

  String _contrastLabel(ContrastMode mode) => switch (mode) {
    ContrastMode.standard => 'Standard appearance',
    ContrastMode.highContrastLight => 'High contrast light',
    ContrastMode.highContrastDark => 'High contrast dark',
  };

  String _voiceLangLabel(AppLanguage language) =>
      language == AppLanguage.am ? 'አማርኛ (Amharic)' : 'English & አማርኛ';

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final text = Theme.of(context).textTheme;
    final cubit = context.read<AppSettingsCubit>();
    final settings = context.watch<AppSettingsCubit>().state;
    // Captured during build for route factories called from tap handlers.
    final reduceMotion = appAnimationsDisabled(context);
    final scaleLabel = _scaleLabel(settings.textScale);
    final contrastLabel = _contrastLabel(settings.contrastMode);

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Back to Profile and Settings',
          onPressed: () => Navigator.of(context).maybePop(),
          icon: const Icon(Icons.arrow_back),
        ),
        title: const Text('Accessibility Settings'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: Space.s12),
            child: Semantics(
              button: true,
              label: settings.language == AppLanguage.en
                  ? 'Switch language to Amharic'
                  : 'Switch language to English',
              child: ActionChip(
                label: const Text('EN | አማ'),
                backgroundColor: colors.primaryContainer,
                labelStyle: text.labelSmall?.copyWith(
                  color: colors.onPrimaryContainer,
                ),
                side: BorderSide.none,
                onPressed: cubit.toggleLanguage,
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            Space.s16,
            Space.s8,
            Space.s16,
            Space.s32,
          ),
          children: [
            StaggeredEntrance(
              index: 0,
              child: Semantics(
                container: true,
                label:
                    'Screen reader support. TalkBack supported. '
                    'Buttons, appointment statuses, and forms are labeled for screen readers and follow a logical focus order.',
                child: StitchCard(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _IconTile(
                        icon: Icons.accessibility_new,
                        background: colors.primaryContainer,
                        foreground: colors.onPrimaryContainer,
                      ),
                      const SizedBox(width: Space.s12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: Space.s8,
                              runSpacing: Space.s4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  'Screen reader support',
                                  style: text.titleSmall,
                                ),
                                const StitchStatusBadge(
                                  label: 'TalkBack supported',
                                  tone: StitchBadgeTone.success,
                                ),
                              ],
                            ),
                            const SizedBox(height: Space.s8),
                            Text(
                              'Buttons, appointment statuses, and forms are labeled '
                              'for screen readers and follow a logical focus order.',
                              style: text.bodyMedium?.copyWith(
                                color: colors.text2,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: Space.s20),
            const _SectionLabel(label: 'Live settings preview'),
            const SizedBox(height: Space.s8),
            StaggeredEntrance(
              index: 1,
              child: StitchCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Dr. Dawit Tadesse', style: text.titleSmall),
                              const SizedBox(height: Space.s4),
                              Text(
                                'Cardiology · Black Lion Hospital',
                                style: text.bodyMedium?.copyWith(
                                  color: colors.text2,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: Space.s8),
                        const StitchStatusBadge(
                          label: 'Confirmed',
                          tone: StitchBadgeTone.success,
                        ),
                      ],
                    ),
                    const SizedBox(height: Space.s16),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: () {},
                        icon: const Icon(Icons.qr_code_2),
                        label: const Text('View QR ticket'),
                        style: FilledButton.styleFrom(
                          minimumSize: Size.fromHeight(
                            settings.largeTouchTargets ? 56 : 48,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: Space.s20),
            const _SectionLabel(label: 'Display & readability'),
            const SizedBox(height: Space.s8),
            StaggeredEntrance(
              index: 2,
              child: _SettingsGroup(
                children: [
                  _LinkSetting(
                    icon: Icons.text_fields,
                    title: 'Text size',
                    subtitle: 'Current: $scaleLabel',
                    onTap: () => Navigator.of(context).push(
                      AppPageTransition.route<void>(
                        reduceMotion: reduceMotion,
                        builder: (_) => const TextSizeSettingsScreen(),
                      ),
                    ),
                  ),
                  _LinkSetting(
                    icon: Icons.contrast,
                    title: 'High contrast mode',
                    subtitle: 'Current: $contrastLabel',
                    onTap: () => Navigator.of(context).push(
                      AppPageTransition.route<void>(
                        reduceMotion: reduceMotion,
                        builder: (_) => const HighContrastSettingsScreen(),
                      ),
                    ),
                  ),
                  _SwitchSetting(
                    icon: Icons.touch_app_outlined,
                    title: 'Large touch targets',
                    subtitle: 'Increase buttons to 56 dp for easier tapping',
                    value: settings.largeTouchTargets,
                    onChanged: cubit.setLargeTouchTargets,
                  ),
                  _SwitchSetting(
                    icon: Icons.animation_outlined,
                    title: 'Reduce animations',
                    subtitle: 'Minimize screen transitions and motion',
                    value: settings.reduceAnimations,
                    onChanged: cubit.setReduceAnimations,
                  ),
                ],
              ),
            ),
            const SizedBox(height: Space.s20),
            const _SectionLabel(label: 'Voice & spoken audio'),
            const SizedBox(height: Space.s8),
            StaggeredEntrance(
              index: 3,
              child: _SettingsGroup(
                children: [
                  _SwitchSetting(
                    icon: Icons.record_voice_over_outlined,
                    title: 'Voice assistance',
                    subtitle: 'Use spoken commands to search and navigate',
                    value: settings.voiceAssistance,
                    onChanged: cubit.setVoiceAssistance,
                  ),
                  _SwitchSetting(
                    icon: Icons.volume_up_outlined,
                    title: 'Spoken notifications',
                    subtitle: 'Hear appointment approvals and reminders aloud',
                    value: settings.spokenNotifications,
                    onChanged: cubit.setSpokenNotifications,
                  ),
                  _LinkSetting(
                    icon: Icons.mic_none,
                    title: 'Voice navigation & commands',
                    subtitle:
                        'Language: ${_voiceLangLabel(settings.voiceLanguage)}',
                    onTap: () => Navigator.of(context).push(
                      AppPageTransition.route<void>(
                        reduceMotion: reduceMotion,
                        builder: (_) => const VoiceAssistanceScreen(),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: Space.s20),
            StaggeredEntrance(
              index: 4,
              child: _SettingsGroup(
                children: [
                  _LinkSetting(
                    icon: Icons.verified_user_outlined,
                    title: 'Accessible patient experience',
                    subtitle: 'Preview all ten steps with announcements and 56 dp targets',
                    onTap: () => Navigator.of(context).push(
                      AppPageTransition.route<void>(
                        reduceMotion: reduceMotion,
                        builder: (_) =>
                            const AccessiblePatientExperienceScreen(),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: Space.s20),
            StaggeredEntrance(
              index: 5,
              child: OutlinedButton.icon(
                onPressed: () => _reset(context),
                icon: const Icon(Icons.restart_alt),
                label: const Text('Reset accessibility settings'),
              ),
            ),
            const SizedBox(height: Space.s12),
            Text(
              'Accessibility settings apply across MediConnect screens.',
              textAlign: TextAlign.center,
              style: text.bodySmall?.copyWith(color: colors.text2),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) => Text(
    label,
    style: Theme.of(context).textTheme.labelLarge
        ?.copyWith(color: context.colors.text2),
  );
}

class _IconTile extends StatelessWidget {
  const _IconTile({
    required this.icon,
    required this.background,
    required this.foreground,
  });

  final IconData icon;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) => Container(
    width: 44,
    height: 44,
    decoration: BoxDecoration(color: background, borderRadius: Radii.md),
    child: Icon(icon, color: foreground),
  );
}

class _SettingsGroup extends StatelessWidget {
  const _SettingsGroup({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => StitchCard(
    padding: EdgeInsets.zero,
    child: Column(
      children: [
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0) const Divider(height: 1, indent: 68),
          children[i],
        ],
      ],
    ),
  );
}

class _LinkSetting extends StatelessWidget {
  const _LinkSetting({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final text = Theme.of(context).textTheme;
    return Semantics(
      button: true,
      label: '$title. $subtitle',
      child: InkWell(
        onTap: onTap,
        borderRadius: Radii.lg,
        child: Padding(
          padding: const EdgeInsets.all(Space.s16),
          child: Row(
            children: [
              _IconTile(
                icon: icon,
                background: colors.primaryContainer,
                foreground: colors.onPrimaryContainer,
              ),
              const SizedBox(width: Space.s12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: text.titleSmall),
                    const SizedBox(height: Space.s4),
                    Text(
                      subtitle,
                      style: text.bodyMedium?.copyWith(color: colors.text2),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: Space.s8),
              const Icon(Icons.chevron_right),
            ],
          ),
        ),
      ),
    );
  }
}

class _SwitchSetting extends StatelessWidget {
  const _SwitchSetting({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final text = Theme.of(context).textTheme;
    return Semantics(
      container: true,
      button: true,
      toggled: value,
      label: title,
      value: subtitle,
      child: InkWell(
        onTap: () => onChanged(!value),
        borderRadius: Radii.lg,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: Space.s16,
            vertical: Space.s12,
          ),
          child: Row(
            children: [
              ExcludeSemantics(
                child: _IconTile(
                  icon: icon,
                  background: colors.surface2,
                  foreground: colors.text1,
                ),
              ),
              const SizedBox(width: Space.s12),
              Expanded(
                child: ExcludeSemantics(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: text.titleSmall),
                      const SizedBox(height: Space.s4),
                      Text(
                        subtitle,
                        style: text.bodyMedium?.copyWith(color: colors.text2),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: Space.s8),
              ExcludeSemantics(
                child: IgnorePointer(
                  child: Switch.adaptive(value: value, onChanged: onChanged),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
