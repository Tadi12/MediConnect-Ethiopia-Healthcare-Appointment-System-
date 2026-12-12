import 'package:speech_to_text/speech_to_text.dart';

typedef VoicePartialCallback = void Function(String text);
typedef VoiceFinalCallback = void Function(String text);
typedef VoiceErrorCallback = void Function(String message);
typedef VoiceDoneCallback = void Function();

/// Voice recognition boundary.
///
/// The production implementation uses `speech_to_text`; tests can inject a
/// fake through `AppServices` and never touch platform channels.
abstract class VoiceInputService {
  Future<bool> initialize({required String localeId});

  Future<void> listen({
    required VoicePartialCallback onPartial,
    required VoiceFinalCallback onFinal,
    required VoiceErrorCallback onError,
    required VoiceDoneCallback onDone,
  });

  Future<void> stop();
  Future<void> cancel();
}

/// Real speech recognition backed by the device's speech service.
///
/// Initialization is lazy and tolerant: if the device has no recognizer, the
/// screen shows its honest "microphone unavailable" state.
class SpeechToTextVoiceInputService implements VoiceInputService {
  SpeechToTextVoiceInputService([SpeechToText? speech])
    : _speech = speech ?? SpeechToText();

  final SpeechToText _speech;
  bool _ready = false;
  String _localeId = 'en_US';
  VoiceErrorCallback? _onError;
  VoiceDoneCallback? _onDone;

  @override
  Future<bool> initialize({required String localeId}) async {
    _localeId = localeId;
    if (_ready) return true;
    try {
      _ready = await _speech.initialize(
        onError: (error) {
          final message = error.errorMsg;
          if (message.isEmpty || message == 'error_no_match') {
            _onDone?.call();
            return;
          }
          _onError?.call(message);
        },
        onStatus: (status) {
          if (status == SpeechToText.doneStatus ||
              status == SpeechToText.notListeningStatus) {
            _onDone?.call();
          }
        },
      );
      return _ready;
    } catch (_) {
      _ready = false;
      return false;
    }
  }

  @override
  Future<void> listen({
    required VoicePartialCallback onPartial,
    required VoiceFinalCallback onFinal,
    required VoiceErrorCallback onError,
    required VoiceDoneCallback onDone,
  }) async {
    _onError = onError;
    _onDone = onDone;
    try {
      await _speech.listen(
        onResult: (result) {
          if (result.finalResult) {
            onFinal(result.recognizedWords);
          } else {
            onPartial(result.recognizedWords);
          }
        },
        listenOptions: SpeechListenOptions(
          partialResults: true,
          cancelOnError: true,
          listenMode: ListenMode.dictation,
          localeId: _localeId,
          pauseFor: const Duration(seconds: 3),
          listenFor: const Duration(seconds: 45),
        ),
      );
    } catch (error) {
      onError(error.toString());
    }
  }

  @override
  Future<void> stop() async {
    try {
      await _speech.stop();
    } catch (_) {
      _onDone?.call();
    }
  }

  @override
  Future<void> cancel() async {
    try {
      await _speech.cancel();
    } catch (_) {
      // Nothing to cancel when the plugin is unavailable.
    }
  }
}
