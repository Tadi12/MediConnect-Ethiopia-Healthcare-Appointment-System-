import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../design/stitch_widgets.dart';
import '../../../design/tokens.dart';

class _ContrastChoice {
  const _ContrastChoice(this.mode, this.title, this.description);

  final ContrastMode mode;
  final String title;
  final String description;
}

const _contrastChoices = <_ContrastChoice>[
  _ContrastChoice(
    ContrastMode.standard,
    'Standard appearance',
    'Default MediConnect light and dark palette',
  ),
  _ContrastChoice(
    ContrastMode.highContrastLight,
    'High contrast light',
    'Maximum contrast borders and dark text on white',
  ),
  _ContrastChoice(
    ContrastMode.highContrastDark,
    'High contrast dark',
    'Deep dark surfaces with bright, legible text',
  ),
];

/// Screen C — choose standard or a high-contrast appearance and preview how
/// text, buttons, cards, and appointment statuses render.
class HighContrastSettingsScreen extends StatelessWidget {
  const HighContrastSettingsScreen({super.key});

  void _save(BuildContext context) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Contrast mode saved.'),
        duration: Duration(milliseconds: 1500),
      ),
    );
    Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<AppSettingsCubit>().state;
    final cubit = context.read<AppSettingsCubit>();
    final t = Theme.of(context).textTheme;
    final c = context.colors;

    return Scaffold(
      body: SafeArea(
        top: false,
        child: MediConnectTealPage(
          header: MediConnectTealHeader(
            centerTitle: true,
            title: 'High Contrast Mode',
            onBack: () => Navigator.of(context).maybePop(),
            backTooltip: appStringsOf(context).t('Back to Accessibility Settings'),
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
            Text('Select contrast appearance', style: t.titleSmall),
            const SizedBox(height: Space.s4),
            Text(
              'High contrast strengthens borders and text contrast across '
              'every MediConnect screen, for every role.',
              style: t.bodyMedium?.copyWith(color: c.text2),
            ),
            const SizedBox(height: Space.s12),
            StitchCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  for (var i = 0; i < _contrastChoices.length; i++) ...[
                    if (i > 0)
                      const Divider(
                        height: 1,
                        indent: Space.s16,
                        endIndent: Space.s16,
                      ),
                    _ContrastOption(
                      choice: _contrastChoices[i],
                      selected:
                          settings.contrastMode == _contrastChoices[i].mode,
                      onTap: () =>
                          cubit.setContrastMode(_contrastChoices[i].mode),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: Space.s24),
            Text('Component and status preview', style: t.titleSmall),
            const SizedBox(height: Space.s8),
            const _ContrastPreview(),
            const SizedBox(height: Space.s16),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.info_outline, size: 20, color: c.text2),
                const SizedBox(width: Space.s8),
                Expanded(
                  child: Text(
                    'Appointment status is always written out in words — '
                    'never shown by color alone.',
                    style: t.bodySmall?.copyWith(color: c.text2),
                  ),
                ),
              ],
            ),
          ],
                ),
              ),
            ),
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            Space.s16,
            Space.s8,
            Space.s16,
            Space.s16,
          ),
          child: SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: () => _save(context),
              icon: const Icon(Icons.check),
              label: const Text('Save contrast mode'),
            ),
          ),
        ),
      ),
    );
  }
}

class _ContrastOption extends StatelessWidget {
  const _ContrastOption({
    required this.choice,
    required this.selected,
    required this.onTap,
  });

  final _ContrastChoice choice;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;

    return Semantics(
      button: true,
      selected: selected,
      label: '${choice.title}. ${choice.description}',
      child: InkWell(
        onTap: onTap,
        borderRadius: Radii.lg,
        child: Padding(
          padding: const EdgeInsets.all(Space.s16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(choice.title, style: t.titleSmall),
                    const SizedBox(height: Space.s4),
                    Text(
                      choice.description,
                      style: t.bodyMedium?.copyWith(color: c.text2),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: Space.s12),
              ExcludeSemantics(
                child: Icon(
                  selected ? Icons.check_circle : Icons.radio_button_unchecked,
                  size: 24,
                  color: selected ? c.brand : c.text3,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ContrastPreview extends StatelessWidget {
  const _ContrastPreview();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;

    return StitchCard(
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
                    Text("St. Paul's Hospital", style: t.titleMedium),
                    const SizedBox(height: Space.s2),
                    Text(
                      'Dr. Tigist Haile · Pediatrics',
                      style: t.bodyMedium?.copyWith(color: c.text2),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: Space.s8),
              const StitchMonoBadge(text: 'MC-8510'),
            ],
          ),
          const SizedBox(height: Space.s16),
          Wrap(
            spacing: Space.s8,
            runSpacing: Space.s8,
            children: [
              StitchStatusBadge(
                label: appStringsOf(context).t('Confirmed'),
                tone: StitchBadgeTone.success,
              ),
              StitchStatusBadge(
                label: appStringsOf(context).t('Pending'),
                tone: StitchBadgeTone.warning,
              ),
              StitchStatusBadge(
                label: appStringsOf(context).t('Cancelled'),
                tone: StitchBadgeTone.error,
              ),
            ],
          ),
          const SizedBox(height: Space.s16),
          Text('Buttons', style: t.labelLarge?.copyWith(color: c.text2)),
          const SizedBox(height: Space.s8),
          IgnorePointer(
            child: ExcludeSemantics(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FilledButton(
                    onPressed: () {},
                    child: const Text('Confirm appointment'),
                  ),
                  const SizedBox(height: Space.s8),
                  OutlinedButton.icon(
                    onPressed: () {},
                    icon: const Icon(Icons.directions_outlined),
                    label: const Text('Get directions'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
