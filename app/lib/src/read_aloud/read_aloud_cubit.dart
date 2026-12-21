import 'package:flutter_bloc/flutter_bloc.dart';

import 'speaker.dart';

/// The text being read aloud, or null when quiet.
class ReadAloudCubit extends Cubit<String?> {
  ReadAloudCubit(this._speaker) : super(null);

  final Speaker _speaker;

  Future<void> read(String text) async {
    if (state != null) await _speaker.stop();
    if (isClosed) return;
    emit(text);
    await _speaker.speak(
      text,
      onDone: () {
        if (!isClosed && state == text) emit(null);
      },
    );
  }

  Future<void> stop() async {
    await _speaker.stop();
    if (isClosed) return;
    emit(null);
  }

  @override
  Future<void> close() async {
    await _speaker.stop();
    return super.close();
  }
}
