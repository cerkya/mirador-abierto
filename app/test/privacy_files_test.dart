import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mirador/src/medicinas/recordatorios.dart';
import 'package:mirador/src/obras/obras_seguidas.dart';
import 'package:mirador/src/quejas/mis_quejas.dart';
import 'package:mirador/src/rutas/recientes_store.dart';

import 'medicinas/fixtures.dart';

void main() {
  late Directory dir;
  late List<String> logs;
  late DebugPrintCallback original;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('privacy');
    logs = [];
    original = debugPrint;
    debugPrint = (message, {wrapWidth}) => logs.add(message ?? '');
  });

  tearDown(() {
    debugPrint = original;
    dir.deleteSync(recursive: true);
  });

  const secret = 'Losartán 50 mg radicado 12345';

  Future<void> unreadable(
    String folder,
    String name,
    Future<Object> Function(Directory directory) read,
  ) async {
    final directory = Directory('${dir.path}/$folder')..createSync();
    File('${directory.path}/$name').writeAsStringSync('{"x": "$secret" nope');
    expect(await read(directory), isEmpty);
    expect(logs, isNotEmpty);
    expect(logs.join(), isNot(contains(secret)));
    expect(logs.join(), contains('FormatException'));
  }

  test('an unreadable reminders file logs only the exception type', () {
    return unreadable(
      'recordatorios',
      'recordatorios.json',
      (d) => FileRecordatoriosStore(
        directory: d,
        backup: FakeBackupExclusion(),
      ).leer(),
    );
  });

  test('an unreadable filed-complaints file logs only the exception type', () {
    return unreadable(
      'quejas',
      'enviadas.json',
      (d) => FileMisQuejasStore(
        directory: d,
        backup: FakeBackupExclusion(),
      ).leer(),
    );
  });

  test('an unreadable followed-works file logs only the exception type', () {
    return unreadable(
      'obras',
      'seguidas.json',
      (d) => FileObrasSeguidasStore(
        directory: d,
        backup: FakeBackupExclusion(),
      ).leer(),
    );
  });

  test('an unreadable recent-trips file logs only the exception type', () {
    return unreadable(
      'rutas',
      'recientes.json',
      (d) => FileRecientesRutasStore(
        directory: d,
        backup: FakeBackupExclusion(),
      ).leer(),
    );
  });
}
