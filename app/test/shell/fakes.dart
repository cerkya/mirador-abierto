import 'package:mirador/src/read_aloud/speaker.dart';

class FakeSpeaker implements Speaker {
  final spoken = <String>[];
  int stops = 0;
  void Function()? _onDone;

  @override
  Future<void> speak(String text, {required void Function() onDone}) async {
    spoken.add(text);
    _onDone = onDone;
  }

  @override
  Future<void> stop() async {
    stops++;
    _onDone = null;
  }

  void finish() {
    final done = _onDone;
    _onDone = null;
    done?.call();
  }
}
