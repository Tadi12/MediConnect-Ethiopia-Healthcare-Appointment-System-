import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/services/app_services.dart';
import '../../../core/services/voice_command_parser.dart';
import '../../../core/services/voice_input_service.dart';
import '../../../design/stitch_widgets.dart';
import '../../../design/tokens.dart';

enum _VoiceUiState { ready, listening, processing, completed, unavailable }

const _sampleCommands = <String>[
  'Find hospitals near me',
  'Search for a cardiologist',
  'Show my appointments',
  'Open my appointment history',
  'Find hospitals in Addis Ababa',
];

/// Screen D — optional voice assistance with a clear listening state machine.
///
/// When the app provides a [VoiceInputService] the microphone uses the
/// device's speech recognizer. Without one (widget tests, previews) the same
/// state machine is driven by short local timers.
class VoiceAssistanceScreen extends StatefulWidget {
  const VoiceAssistanceScreen({super.key});

  @override
  State<VoiceAssistanceScreen> createState() => _VoiceAssistanceScreenState();
}

class _VoiceAssistanceScreenState extends State<VoiceAssistanceScreen> {
  _VoiceUiState _state = _VoiceUiState.ready;
  String _spokenCommand = _sampleCommands.first;
  Timer? _timer;
  VoiceInputService? _voiceService;
  bool _servicesResolved = false;
  bool _usingDevice = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_servicesResolved) return;
    _voiceService = AppServices.maybeOf(context)?.voiceInput;
    _servicesResolved = true;
  }

  @override
  void dispose() {
    _timer?.cancel();
    if (_usingDevice) _voiceService?.cancel();
    super.dispose();
  }

  void _announce(BuildContext context, String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  void _onMicTap(bool enabled) {
    if (!enabled) {
      _announce(context, 'Turn on voice assistance to use the microphone.');
      return;
    }
    if (_state == _VoiceUiState.listening) {
      if (_usingDevice && _voiceService != null) {
        _voiceService!.stop();
      } else {
        _advanceToProcessing();
      }
      return;
    }
    final service = _voiceService;
    if (service != null) {
      _beginDeviceListening(service);
    } else {
      _beginListening(_spokenCommand);
    }
  }

  void _runCommand(bool enabled, String command) {
    if (!enabled) {
      _announce(context, 'Turn on voice assistance to use the microphone.');
      return;
    }
    _beginListening(command);
  }

  void _beginListening(String command) {
    _timer?.cancel();
    setState(() {
      _spokenCommand = command;
      _state = _VoiceUiState.listening;
      _usingDevice = false;
    });
    _timer = Timer(const Duration(milliseconds: 1600), _advanceToProcessing);
  }

  Future<void> _beginDeviceListening(VoiceInputService service) async {
    _timer?.cancel();
    final settings = context.read<AppSettingsCubit>().state;
    final s = AppStrings(settings.language);
    final localeId = settings.voiceLanguage == AppLanguage.am
        ? 'am_ET'
        : 'en_US';
    setState(() {
      _spokenCommand = '';
      _state = _VoiceUiState.listening;
      _usingDevice = true;
    });
    final ready = await service.initialize(localeId: localeId);
    if (!mounted || !_usingDevice) return;
    if (!ready) {
      setState(() => _state = _VoiceUiState.unavailable);
      _announce(
        context,
        s.pick(
          en: 'Microphone unavailable. Grant microphone access in device settings.',
          am: 'ማይክራፎን አይገኝም። በመሣሪያ ቅንብሮች ውስጥ የማይክራፎን ፈቃድ ይስጡ።',
          om: 'Maayikirafooniin hin argamu. Qindaa\'ina meeshaa keessatti hayyama maayikirafoonii kennaa.',
          ti: 'ማይክሮፎን ኣይርከብን። ኣብ ቅጥዕታት መሳርሒ ፍቓድ ማይክሮፎን ሃቡ።',
        ),
      );
      return;
    }
    await service.listen(
      onPartial: (text) {
        if (!mounted || !_usingDevice) return;
        final heard = text.trim();
        if (heard.isEmpty) return;
        setState(() => _spokenCommand = heard);
      },
      onFinal: (text) {
        if (!mounted || !_usingDevice) return;
        final heard = text.trim();
        if (heard.isNotEmpty) {
          setState(() => _spokenCommand = heard);
        }
        _advanceToProcessing();
      },
      onError: (message) {
        if (!mounted || !_usingDevice) return;
        setState(() => _state = _VoiceUiState.unavailable);
        _announce(
          context,
          s.pick(
            en: 'Speech recognition failed. Check the microphone or device settings.',
            am: 'ድምፅ መለየት አልተቻለም። በማይክራፎን ወይም በመሣሪያ ቅንብሮች ይሞክሩ።',
            om: 'Hubannoon sagalee hin milkoofne. Maayikirafoonii ykn qindaa\'ina meeshaa mirkaneessaa.',
            ti: 'ምልላይ ድምጺ ኣይተሳኽዐን። ማይክሮፎን ወይ ቅጥዕታት መሳርሒ ኣረጋግጹ።',
          ),
        );
      },
      onDone: () {
        if (!mounted || !_usingDevice) return;
        if (_state == _VoiceUiState.listening) _advanceToProcessing();
      },
    );
  }

  void _advanceToProcessing() {
    if (!mounted) return;
    if (_state == _VoiceUiState.processing ||
        _state == _VoiceUiState.completed) {
      return;
    }
    setState(() => _state = _VoiceUiState.processing);
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 900), () {
      if (!mounted) return;
      setState(() {
        _state = _VoiceUiState.completed;
        _usingDevice = false;
      });
      final settings = context.read<AppSettingsCubit>().state;
      if (settings.voiceAssistance && settings.spokenNotifications) {
        final action = VoiceCommandParser.parse(_spokenCommand);
        final lang = settings.voiceLanguage == AppLanguage.am ? 'am' : 'en';
        AppServices.maybeOf(
          context,
        )?.voiceOutput?.speak(action.summary, languageCode: lang);
      }
    });
  }

  void _previewState(_VoiceUiState state) {
    _timer?.cancel();
    if (_usingDevice) _voiceService?.cancel();
    setState(() {
      _state = state;
      _usingDevice = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<AppSettingsCubit>().state;
    final s = AppStrings(settings.language);
    final cubit = context.read<AppSettingsCubit>();
    final enabled = settings.voiceAssistance;
    final t = Theme.of(context).textTheme;
    final c = context.colors;

    return Scaffold(
      body: SafeArea(
        top: false,
        child: MediConnectTealPage(
          header: MediConnectTealHeader(
            centerTitle: true,
            title: s.t('Voice Assistance'),
            onBack: () => Navigator.of(context).maybePop(),
            backTooltip: s.t('Back'),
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
            StitchCard(
              child: _VoiceSwitch(
                icon: Icons.record_voice_over_outlined,
                title: 'Enable voice assistance',
                subtitle: 'Optional hands-free search, spoken updates, and voice navigation.',
                value: enabled,
                onChanged: (value) {
                  if (!value) {
                    _timer?.cancel();
                    if (_usingDevice) _voiceService?.cancel();
                    setState(() {
                      _state = _VoiceUiState.ready;
                      _usingDevice = false;
                    });
                  }
                  cubit.setVoiceAssistance(value);
                },
              ),
            ),
            const SizedBox(height: Space.s16),
            StitchCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Voice command', style: t.titleSmall),
                  const SizedBox(height: Space.s4),
                  Text(
                    'Tap the microphone to listen with your device. The chips '
                    'preview each listening state.',
                    style: t.bodyMedium?.copyWith(color: c.text2),
                  ),
                  const SizedBox(height: Space.s12),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _StateChip(
                          label: s.t('Ready'),
                          selected: _state == _VoiceUiState.ready,
                          onTap: () => _previewState(_VoiceUiState.ready),
                        ),
                        _StateChip(
                          label: s.t('Listening'),
                          selected: _state == _VoiceUiState.listening,
                          onTap: () => _previewState(_VoiceUiState.listening),
                        ),
                        _StateChip(
                          label: s.t('Processing'),
                          selected: _state == _VoiceUiState.processing,
                          onTap: () => _previewState(_VoiceUiState.processing),
                        ),
                        _StateChip(
                          label: s.t('Completed'),
                          selected: _state == _VoiceUiState.completed,
                          onTap: () => _previewState(_VoiceUiState.completed),
                        ),
                        _StateChip(
                          label: s.t('No mic'),
                          selected: _state == _VoiceUiState.unavailable,
                          onTap: () => _previewState(_VoiceUiState.unavailable),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: Space.s20),
                  Center(
                    child: _MicButton(
                      state: _state,
                      enabled: enabled,
                      onTap: () => _onMicTap(enabled),
                    ),
                  ),
                  const SizedBox(height: Space.s16),
                  _VoiceStatus(state: _state, command: _spokenCommand),
                  if (_state == _VoiceUiState.completed) ...[
                    const SizedBox(height: Space.s16),
                    FilledButton.icon(
                      onPressed: () {
                        final action = VoiceCommandParser.parse(
                          _spokenCommand,
                        );
                        VoiceCommandBus.dispatch(action);
                        if (Navigator.of(context).canPop()) {
                          Navigator.of(context).popUntil((r) => r.isFirst);
                        }
                      },
                      icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                      label: Text(
                        VoiceCommandParser.parse(_spokenCommand).summary,
                      ),
                    ),
                  ],
                  if (_state == _VoiceUiState.unavailable) ...[
                    const SizedBox(height: Space.s16),
                    OutlinedButton.icon(
                      onPressed: () => _announce(
                        context,
                        'Open Android Settings, then Permissions, then '
                        'Microphone to grant access.',
                      ),
                      icon: const Icon(Icons.settings_outlined),
                      label: const Text('Open device settings'),
                    ),
                  ],
                  const SizedBox(height: Space.s16),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.info_outline, size: 20, color: c.text2),
                      const SizedBox(width: Space.s8),
                      Expanded(
                        child: Text(
                          'Microphone access is used only while you press the '
                          'voice button to recognize healthcare commands. '
                          'Every action is also available by touch.',
                          style: t.bodySmall?.copyWith(color: c.text2),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: Space.s24),
            Text(
              'Voice language',
              style: t.labelLarge?.copyWith(color: c.text2),
            ),
            const SizedBox(height: Space.s8),
            StitchCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  _LanguageOption(
                    title: 'English',
                    subtitle: 'Search and read commands in English',
                    selected: settings.voiceLanguage == AppLanguage.en,
                    onTap: () => cubit.setVoiceLanguage(AppLanguage.en),
                  ),
                  const Divider(
                    height: 1,
                    indent: Space.s16,
                    endIndent: Space.s16,
                  ),
                  _LanguageOption(
                    title: 'አማርኛ',
                    subtitle: 'Amharic voice commands and spoken updates',
                    selected: settings.voiceLanguage == AppLanguage.am,
                    onTap: () => cubit.setVoiceLanguage(AppLanguage.am),
                  ),
                ],
              ),
            ),
            const SizedBox(height: Space.s24),
            Text(
              'Voice feedback',
              style: t.labelLarge?.copyWith(color: c.text2),
            ),
            const SizedBox(height: Space.s8),
            StitchCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  _VoiceSwitch(
                    icon: Icons.volume_up_outlined,
                    title: 'Spoken appointment updates',
                    subtitle: 'Announce confirmed and pending changes aloud',
                    value: settings.spokenNotifications,
                    onChanged: cubit.setSpokenNotifications,
                    padded: true,
                  ),
                  const Divider(
                    height: 1,
                    indent: Space.s16,
                    endIndent: Space.s16,
                  ),
                  _VoiceSwitch(
                    icon: Icons.assistant_navigation,
                    title: 'Voice navigation instructions',
                    subtitle: 'Guide through each booking step aloud',
                    value: settings.voiceNavigation,
                    onChanged: cubit.setVoiceNavigation,
                    padded: true,
                  ),
                  const Divider(
                    height: 1,
                    indent: Space.s16,
                    endIndent: Space.s16,
                  ),
                  _VoiceSwitch(
                    icon: Icons.search,
                    title: 'Voice search',
                    subtitle: 'Search hospitals and doctors by speaking',
                    value: settings.voiceSearch,
                    onChanged: cubit.setVoiceSearch,
                    padded: true,
                  ),
                ],
              ),
            ),
            const SizedBox(height: Space.s24),
            Text('Try saying', style: t.labelLarge?.copyWith(color: c.text2)),
            const SizedBox(height: Space.s8),
            StitchCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  for (var i = 0; i < _sampleCommands.length; i++) ...[
                    if (i > 0)
                      const Divider(
                        height: 1,
                        indent: Space.s16,
                        endIndent: Space.s16,
                      ),
                    _CommandRow(
                      command: _sampleCommands[i],
                      onTap: () => _runCommand(enabled, _sampleCommands[i]),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: Space.s16),
            TextButton.icon(
              onPressed: () => Navigator.of(context).maybePop(),
              icon: const Icon(Icons.search),
              label: const Text('Use manual search instead'),
            ),
            const SizedBox(height: Space.s8),
            Text(
              'Voice assistance stays optional. Search, booking, and every '
              'appointment action work without it.',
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

class _VoiceStatus extends StatelessWidget {
  const _VoiceStatus({required this.state, required this.command});

  final _VoiceUiState state;
  final String command;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;

    final (
      String title,
      String message,
      IconData icon,
      Color tone,
    ) = switch (state) {
      _VoiceUiState.ready => (
        'Ready to listen',
        'Tap the microphone and say a command.',
        Icons.mic_none,
        c.text2,
      ),
      _VoiceUiState.listening => (
        'Listening',
        'Speak clearly in English or Amharic. Tap the microphone again to stop.',
        Icons.mic,
        c.brand,
      ),
      _VoiceUiState.processing => (
        'Processing voice command',
        'Recognizing "${command.isEmpty ? 'voice command' : command}".',
        Icons.graphic_eq,
        c.brand,
      ),
      _VoiceUiState.completed => (
        'Command completed',
        command.isEmpty
            ? 'Command recognized. Continue with touch or say another command.'
            : 'Recognized "$command". Continue with the matching search or appointment shortcut.',
        Icons.check_circle_outline,
        c.success,
      ),
      _VoiceUiState.unavailable => (
        'Microphone unavailable',
        'Microphone access is off. You can still search and book every step by touch.',
        Icons.mic_off_outlined,
        c.warning,
      ),
    };

    return Semantics(
      container: true,
      liveRegion: true,
      label: '$title. $message',
      child: ExcludeSemantics(
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 20, color: tone),
                const SizedBox(width: Space.s8),
                Flexible(child: Text(title, style: t.titleSmall)),
              ],
            ),
            const SizedBox(height: Space.s4),
            Text(
              message,
              textAlign: TextAlign.center,
              style: t.bodyMedium?.copyWith(color: c.text2),
            ),
          ],
        ),
      ),
    );
  }
}

class _MicButton extends StatelessWidget {
  const _MicButton({
    required this.state,
    required this.enabled,
    required this.onTap,
  });

  final _VoiceUiState state;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final listening = state == _VoiceUiState.listening;
    final muted = !enabled || state == _VoiceUiState.unavailable;
    final label = switch (state) {
      _VoiceUiState.ready => 'Start a voice command',
      _VoiceUiState.listening => 'Listening. Tap to stop.',
      _VoiceUiState.processing => 'Processing voice command',
      _VoiceUiState.completed => 'Command completed. Tap to start again.',
      _VoiceUiState.unavailable => 'Microphone unavailable',
    };

    return Semantics(
      container: true,
      button: true,
      enabled: enabled,
      label: label,
      onTap: onTap,
      child: ExcludeSemantics(
        child: IconButton.filled(
          onPressed: onTap,
          tooltip: null,
          style: IconButton.styleFrom(
            backgroundColor: muted ? c.surface2 : c.brand,
            foregroundColor: muted ? c.text2 : c.onBrand,
            minimumSize: const Size(88, 88),
            shape: const CircleBorder(),
            side: listening ? BorderSide(color: c.brand, width: 4) : null,
          ),
          iconSize: 36,
          icon: Icon(
            state == _VoiceUiState.unavailable
                ? Icons.mic_off_outlined
                : state == _VoiceUiState.processing
                ? Icons.graphic_eq
                : Icons.mic,
          ),
        ),
      ),
    );
  }
}

class _StateChip extends StatelessWidget {
  const _StateChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(right: Space.s8),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) => onTap(),
        showCheckmark: false,
        backgroundColor: c.surface1,
        selectedColor: c.brand,
        labelStyle: t.labelMedium?.copyWith(
          color: selected ? c.onBrand : c.text1,
        ),
        side: BorderSide(color: selected ? c.brand : c.borderSubtle),
      ),
    );
  }
}

class _LanguageOption extends StatelessWidget {
  const _LanguageOption({
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    return Semantics(
      button: true,
      selected: selected,
      label: '$title. $subtitle',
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
                    Text(title, style: t.titleSmall),
                    const SizedBox(height: Space.s4),
                    Text(
                      subtitle,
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

class _CommandRow extends StatelessWidget {
  const _CommandRow({required this.command, required this.onTap});

  final String command;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    return Semantics(
      button: true,
      label: 'Run voice command: $command',
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: Space.s16,
            vertical: Space.s12,
          ),
          child: Row(
            children: [
              Icon(Icons.mic_none, size: 20, color: c.text2),
              const SizedBox(width: Space.s12),
              Expanded(
                child: Text(
                  '"$command"',
                  style: t.bodyLarge?.copyWith(color: c.text1),
                ),
              ),
              const SizedBox(width: Space.s8),
              Icon(Icons.chevron_right, size: 20, color: c.text3),
            ],
          ),
        ),
      ),
    );
  }
}

class _VoiceSwitch extends StatelessWidget {
  const _VoiceSwitch({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
    this.padded = false,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;
  final bool padded;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    final row = Padding(
      padding: EdgeInsets.symmetric(
        horizontal: padded ? Space.s16 : 0,
        vertical: Space.s12,
      ),
      child: Row(
        children: [
          ExcludeSemantics(
            child: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: c.surface2,
                borderRadius: Radii.md,
              ),
              child: Icon(icon, color: c.text1),
            ),
          ),
          const SizedBox(width: Space.s12),
          Expanded(
            child: ExcludeSemantics(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: t.titleSmall),
                  const SizedBox(height: Space.s4),
                  Text(subtitle, style: t.bodyMedium?.copyWith(color: c.text2)),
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
    );

    return Semantics(
      container: true,
      button: true,
      toggled: value,
      label: title,
      value: subtitle,
      child: InkWell(
        onTap: () => onChanged(!value),
        borderRadius: Radii.lg,
        child: row,
      ),
    );
  }
}
