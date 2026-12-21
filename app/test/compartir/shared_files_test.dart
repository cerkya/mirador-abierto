import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mirador/src/compartir/card_sharer.dart';
import 'package:share_plus/share_plus.dart';

void main() {
  late Directory temp;

  setUp(() => temp = Directory.systemTemp.createTempSync('mirador-share-'));
  tearDown(() => temp.deleteSync(recursive: true));

  File put(String path) => File('${temp.path}/$path')
    ..createSync(recursive: true)
    ..writeAsStringSync('Yo, María Pérez, con cédula 123');

  test('purge deletes what earlier shares left and nothing else', () async {
    final ours = put('mirador_compartir/derecho-de-peticion.docx');
    final staged = put('share_plus/derecho-de-peticion.pdf');
    final other = put('libCachedImageData/foto.png');

    await SystemCardSharer(temp: () async => temp).purge();

    expect(ours.existsSync(), isFalse);
    expect(staged.existsSync(), isFalse);
    expect(other.existsSync(), isTrue);
  });

  test('purge with nothing to delete does nothing', () async {
    await SystemCardSharer(temp: () async => temp).purge();
    expect(temp.listSync(), isEmpty);
  });

  group('sharing a file', () {
    final bytes = Uint8List.fromList([1, 2, 3]);

    SystemCardSharer sharer(
      Future<void> Function(XFile file, String? text) send,
    ) => SystemCardSharer(temp: () async => temp, send: send);

    test('deletes the file when the share call returns', () async {
      late String path;
      var existedWhileSharing = false;
      await sharer((file, text) async {
        path = file.path;
        existedWhileSharing = File(file.path).existsSync();
      }).shareFile(bytes, name: 'carta.pdf', mimeType: 'application/pdf');
      expect(existedWhileSharing, isTrue);
      expect(File(path).existsSync(), isFalse);
    });

    test('deletes the file when sharing fails and rethrows', () async {
      late String path;
      final failing = sharer((file, text) async {
        path = file.path;
        throw StateError('no share sheet');
      });
      await expectLater(
        failing.shareFile(
          bytes,
          name: 'carta.pdf',
          mimeType: 'application/pdf',
        ),
        throwsStateError,
      );
      expect(File(path).existsSync(), isFalse);
    });

    test('an image share passes its text and also leaves no file', () async {
      String? sentText;
      late String path;
      await sharer((file, text) async {
        path = file.path;
        sentText = text;
      }).share(bytes, text: 'Mi plazo');
      expect(sentText, 'Mi plazo');
      expect(File(path).existsSync(), isFalse);
    });
  });
}
