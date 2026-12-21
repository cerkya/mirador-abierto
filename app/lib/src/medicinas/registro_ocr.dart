import 'dart:io';

import 'package:flutter/services.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image_picker/image_picker.dart';

const _digit = '[0-9OoIl]';
final _registro = RegExp(
  '(?<![0-9A-Za-z])($_digit{4})\\s*M\\s*[-–.]?\\s*($_digit{4,7})'
  '(?:\\s*[-–.]?\\s*R\\s*($_digit{1,2}))?(?![0-9A-Za-z])',
);

String _digits(String raw) =>
    raw.replaceAll(RegExp('[Oo]'), '0').replaceAll(RegExp('[Il]'), '1');

/// Finds the INVIMA registros sanitarios in text read from a box, such as
/// `2019M-0012345-R1`, fixing the letters text recognition takes for digits.
List<String> registrosEnTexto(String texto) {
  final found = <String>[];
  for (final match in _registro.allMatches(texto)) {
    final year = _digits(match.group(1)!);
    if (!year.startsWith('19') && !year.startsWith('20')) continue;
    final renewal = match.group(3);
    final registro = [
      '${year}M',
      _digits(match.group(2)!),
      if (renewal != null) 'R${_digits(renewal)}',
    ].join('-');
    if (!found.contains(registro)) found.add(registro);
  }
  return found;
}

/// What came back from photographing a medicine box.
sealed class LecturaCaja {
  const LecturaCaja();
}

/// The text read on the photo.
class LecturaLeida extends LecturaCaja {
  const LecturaLeida(this.texto);
  final String texto;
}

/// The person closed the camera without taking a photo.
class LecturaCancelada extends LecturaCaja {
  const LecturaCancelada();
}

/// The camera or the text recognition failed.
class LecturaFallida extends LecturaCaja {
  const LecturaFallida();
}

/// Takes a photo of a medicine box and reads its text on the phone.
abstract interface class LectorDeCaja {
  Future<LecturaCaja> leer();
}

/// Reads the box with the system camera and on-device text recognition. The
/// photo is deleted as soon as it is read and never leaves the phone.
class CamaraLectorDeCaja implements LectorDeCaja {
  const CamaraLectorDeCaja();

  @override
  Future<LecturaCaja> leer() async {
    final XFile? foto;
    try {
      foto = await ImagePicker().pickImage(
        source: ImageSource.camera,
        maxWidth: 2000,
        requestFullMetadata: false,
      );
    } on PlatformException {
      return const LecturaFallida();
    }
    if (foto == null) return const LecturaCancelada();
    final recognizer = TextRecognizer();
    try {
      final result = await recognizer.processImage(
        InputImage.fromFilePath(foto.path),
      );
      return LecturaLeida(result.text);
    } on PlatformException {
      return const LecturaFallida();
    } finally {
      await recognizer.close();
      final file = File(foto.path);
      if (file.existsSync()) file.deleteSync();
    }
  }
}
