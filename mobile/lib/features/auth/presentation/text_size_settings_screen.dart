import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../design/stitch_widgets.dart';
import '../../../design/tokens.dart';

class TextSizeSettingsScreen extends StatefulWidget {
  const TextSizeSettingsScreen({super.key});

  @override
  State<TextSizeSettingsScreen> createState() => _TextSizeSettingsScreenState();
}

class _TextSizeSettingsScreenState extends State<TextSizeSettingsScreen> {
  static const _scales = [0.85, 1.0, 1.2, 1.4];
  static const _labels = ['Small', 'Normal', 'Large', 'Extra-Large'];

  late int _selected;

  int _indexForScale(double scale) => _scales.indexOf(scale);

  @override
  void initState() {
    super.initState();
    final scale = context.read<AppSettingsCubit>().state.textScale;
    _selected = _indexForScale(scale);
    if (_selected < 0) _selected = 1;
  }

  String get _scaleLabel => '${_labels[_selected]} (${(_scales[_selected] * 100).round()}%)';

  void _apply() {
    context.read<AppSettingsCubit>().setTextScale(_scales[_selected]);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Text size set to $_scaleLabel.'),
        duration: const Duration(milliseconds: 1500),
      ),
    );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final text = Theme.of(context).textTheme;
    final previewScaler = TextScaler.linear(_scales[_selected]);

    return Scaffold(
      body: SafeArea(
        top: false,
        child: MediConnectTealPage(
          header: MediConnectTealHeader(
            centerTitle: true,
            title: 'Text Size Settings',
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
                  Space.s16,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
            Row(
              children: [
                Expanded(
                  child: Text('Live application preview', style: text.labelLarge),
                ),
                StitchStatusBadge(
                  label: _scaleLabel,
                  tone: StitchBadgeTone.info,
                  showDot: false,
                ),
              ],
            ),
            const SizedBox(height: Space.s8),
            StitchCard(
              child: MediaQuery(
                data: MediaQuery.of(context).copyWith(textScaler: previewScaler),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: Space.s8,
                      runSpacing: Space.s8,
                      crossAxisAlignment: WrapCrossAlignment.start,
                      children: [
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 220),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Black Lion Specialized Hospital',
                                style: text.titleMedium,
                              ),
                              const SizedBox(height: Space.s4),
                              Text(
                                'Cardiology Consultation · Thu, Dec 11 at 09:30 AM',
                                style: text.bodyLarge?.copyWith(color: colors.text2),
                              ),
                            ],
                          ),
                        ),
                        StitchStatusBadge(
                          label: appStringsOf(context).t('Confirmed'),
                          tone: StitchBadgeTone.success,
                        ),
                      ],
                    ),
                    const SizedBox(height: Space.s12),
                    Text(
                      'Please arrive 15 minutes before your scheduled '
                      'appointment and show your QR ticket at Reception Desk 2.',
                      style: text.bodyLarge,
                    ),
                    const SizedBox(height: Space.s16),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: () {},
                        icon: const Icon(Icons.qr_code_2),
                        label: const Text('Open QR ticket'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: Space.s20),
            StitchCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Choose text scale', style: text.titleSmall),
                  const SizedBox(height: Space.s4),
                  Text(
                    'Cards and buttons expand to help keep larger text readable.',
                    style: text.bodyMedium?.copyWith(color: colors.text2),
                  ),
                  const SizedBox(height: Space.s16),
                  Semantics(
                    label: appStringsOf(context).t('Text size slider'),
                    value: _scaleLabel,
                    child: Slider(
                      min: 0,
                      max: 3,
                      divisions: 3,
                      value: _selected.toDouble(),
                      label: _scaleLabel,
                      onChanged: (value) =>
                          setState(() => _selected = value.round()),
                    ),
                  ),
                  const SizedBox(height: Space.s8),
                  for (var row = 0; row < 2; row++) ...[
                    if (row > 0) const SizedBox(height: Space.s8),
                    IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (var col = 0; col < 2; col++) ...[
                            if (col > 0) const SizedBox(width: Space.s8),
                            Expanded(
                              child: _TextScaleOptionTile(
                                label: _labels[row * 2 + col],
                                scale: _scales[row * 2 + col],
                                isDefault: row * 2 + col == 1,
                                selected: _selected == row * 2 + col,
                                onTap: () =>
                                    setState(() => _selected = row * 2 + col),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ],
              ),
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
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _apply,
                  icon: const Icon(Icons.check),
                  label: const Text('Apply text size'),
                ),
              ),
              TextButton(
                onPressed: () => setState(() => _selected = 1),
                child: const Text('Reset to default (Normal)'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TextScaleOptionTile extends StatelessWidget {
  const _TextScaleOptionTile({
    required this.label,
    required this.scale,
    required this.isDefault,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final double scale;
  final bool isDefault;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final text = Theme.of(context).textTheme;
    final pct = (scale * 100).round();
    return Semantics(
      inMutuallyExclusiveGroup: true,
      selected: selected,
      button: true,
      label: '$label, $pct percent',
      child: OutlinedButton(
        onPressed: onTap,
        style: OutlinedButton.styleFrom(
          alignment: Alignment.centerLeft,
          padding: const EdgeInsets.all(Space.s12),
          backgroundColor: selected ? colors.primaryContainer : colors.bg,
          foregroundColor: selected ? colors.onPrimaryContainer : colors.text1,
          side: BorderSide(
            color: selected ? colors.brand : colors.borderSubtle,
            width: selected ? 2 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(label, style: text.titleSmall),
            Text(
              isDefault ? '100% default' : '$pct% scale',
              style: text.bodySmall?.copyWith(
                color: selected ? colors.onPrimaryContainer : colors.text2,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
