import 'package:flutter_tts/flutter_tts.dart';

abstract interface class Speaker {
  Future<void> speak(String text, {required void Function() onDone});
  Future<void> stop();
}

/// Reads aloud with the phone's own voice; nothing leaves the device.
class PhoneSpeaker implements Speaker {
  PhoneSpeaker([FlutterTts? tts]) : _tts = tts ?? FlutterTts();

  final FlutterTts _tts;
  bool _ready = false;

  Future<void> _prepare() async {
    if (_ready) return;
    _ready = true;
    final languages =
        (await _tts.getLanguages as List?)?.cast<String>() ?? const [];
    final spanish = ['es-CO', 'es-US', 'es-MX', 'es-ES'];
    await _tts.setLanguage(
      spanish.firstWhere(languages.contains, orElse: () => 'es-ES'),
    );
    await _tts.setSpeechRate(0.45);
  }

  @override
  Future<void> speak(String text, {required void Function() onDone}) async {
    await _prepare();
    _tts.setCompletionHandler(onDone);
    _tts.setCancelHandler(onDone);
    _tts.setErrorHandler((_) => onDone());
    await _tts.speak(text);
  }

  @override
  Future<void> stop() => _tts.stop();
}
