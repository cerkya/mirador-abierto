import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mirador/src/obras/obra.dart';
import 'package:mirador/src/obras/obra_seguida.dart';
import 'package:mirador/src/obras/obras_seguidas.dart';

import '../medicinas/fixtures.dart';
import 'fakes.dart';

void main() {
  late Directory dir;
  late FakeBackupExclusion backup;
  late FileObrasSeguidasStore store;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('obras');
    backup = FakeBackupExclusion();
    store = FileObrasSeguidasStore(
      directory: Directory('${dir.path}/obras'),
      backup: backup,
    );
  });

  tearDown(() => dir.deleteSync(recursive: true));

  test('keeps the followed works in a file left out of backups', () async {
    expect(await store.leer(), isEmpty);
    final cambiada = const ObraSeguida(
      actual: puente,
      vista: Obra(id: 'CO1.PCCNTR.1', objeto: 'PUENTE', estado: 'Aprobado'),
    );
    await store.guardar([cambiada, const ObraSeguida.nueva(colegio)]);
    expect(await store.leer(), [cambiada, const ObraSeguida.nueva(colegio)]);
    expect(backup.excluded, ['${dir.path}/obras/seguidas.json']);
  });

  test('reads an unreadable file as no followed works', () async {
    await store.guardar([const ObraSeguida.nueva(puente)]);
    File('${dir.path}/obras/seguidas.json').writeAsStringSync('{nope');
    expect(await store.leer(), isEmpty);
  });

  test('reads an entry saved by an older version as seen', () async {
    await Directory('${dir.path}/obras').create();
    File(
      '${dir.path}/obras/seguidas.json',
    ).writeAsStringSync('[{"id":"CO1.PCCNTR.2","objeto":"COLEGIO"}]');
    expect(await store.leer(), [
      const ObraSeguida.nueva(Obra(id: 'CO1.PCCNTR.2', objeto: 'COLEGIO')),
    ]);
  });
}
