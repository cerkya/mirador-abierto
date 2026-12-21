import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mirador/src/compartir/card_sharer.dart';

class RecordingCardSharer implements CardSharer {
  final shared = <(Uint8List, String)>[];
  Object? failWith;

  final files = <(Uint8List, String, String)>[];

  final texts = <String>[];

  @override
  Future<void> shareText(String text) async {
    if (failWith != null) throw failWith!;
    texts.add(text);
  }

  @override
  Future<void> share(Uint8List png, {required String text}) async {
    if (failWith != null) throw failWith!;
    shared.add((png, text));
  }

  @override
  Future<void> shareFile(
    Uint8List bytes, {
    required String name,
    required String mimeType,
  }) async {
    if (failWith != null) throw failWith!;
    files.add((bytes, name, mimeType));
  }
}

Future<(Uint8List, String)> shareFromSheet(
  WidgetTester tester,
  RecordingCardSharer sharer,
) async {
  expect(find.text('Así se verá'), findsOneWidget);
  await tester.ensureVisible(find.text('Compartir imagen'));
  await tester.pumpAndSettle();
  await tester.runAsync(() => tester.tap(find.text('Compartir imagen')));
  await tester.runAsync(() async {
    for (var i = 0; i < 40 && sharer.shared.isEmpty; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
  });
  await tester.pumpAndSettle();
  return sharer.shared.single;
}

Future<String> shareLinkFromSheet(
  WidgetTester tester,
  RecordingCardSharer sharer,
) async {
  expect(find.text('Así se verá'), findsOneWidget);
  await tester.ensureVisible(find.text('Compartir enlace'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Compartir enlace'));
  await tester.pumpAndSettle();
  expect(find.text('Así se verá'), findsNothing);
  return sharer.texts.single;
}
