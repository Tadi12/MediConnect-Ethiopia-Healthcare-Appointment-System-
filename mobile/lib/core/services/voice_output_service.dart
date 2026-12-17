import 'package:flutter_tts/flutter_tts.dart';

/// Text-to-speech boundary for spoken notifications and voice feedback.
abstract class VoiceOutputService {
  Future<void> speak(String text, {String languageCode = 'en'});
  Future<void> stop();
}

/// Production TTS implementation backed by `flutter_tts`.
class FlutterTtsVoiceOutputService implements VoiceOutputService {
  FlutterTtsVoiceOutputService([FlutterTts? tts]) : _tts = tts ?? FlutterTts();

  final FlutterTts _tts;
  bool _configured = false;

  @override
  Future<void> speak(String text, {String languageCode = 'en'}) async {
    final clean = text.trim();
    if (clean.isEmpty) return;
    try {
      if (!_configured) {
        await _tts.setSpeechRate(0.5);
        await _tts.setVolume(1.0);
        await _tts.setPitch(1.0);
        _configured = true;
      }
      final preferred = languageCode == 'am' ? 'am-ET' : 'en-US';
      final available = await _tts.isLanguageAvailable(preferred);
      if (available == true) {
        await _tts.setLanguage(preferred);
      } else if (preferred != 'en-US') {
        final fallback = await _tts.isLanguageAvailable('en-US');
        if (fallback == true) {
          await _tts.setLanguage('en-US');
        }
      }
      await _tts.stop();
      await _tts.speak(clean);
    } catch (_) {
      // Tolerate platforms without a native TTS engine.
    }
  }

  @override
  Future<void> stop() async {
    try {
      await _tts.stop();
    } catch (_) {}
  }
}
