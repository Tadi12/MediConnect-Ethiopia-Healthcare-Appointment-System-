import 'package:material_ui/material_ui.dart';

import 'location_service.dart';
import 'voice_input_service.dart';
import 'voice_output_service.dart';

/// App-wide access to optional platform services.
///
/// Widget tests and previews run without this scope, so screens fall back to
/// their honest simulated previews instead of hitting platform channels.
class AppServices extends InheritedWidget {
  const AppServices({
    super.key,
    required this.voiceInput,
    required this.location,
    this.voiceOutput,
    required super.child,
  });

  final VoiceInputService voiceInput;
  final LocationService location;
  final VoiceOutputService? voiceOutput;

  static AppServices? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppServices>();

  @override
  bool updateShouldNotify(AppServices oldWidget) =>
      voiceInput != oldWidget.voiceInput ||
      location != oldWidget.location ||
      voiceOutput != oldWidget.voiceOutput;
}
