import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mirador/src/quejas/queja_tema.dart';
import 'package:mirador/src/quejas/quejas_borrador.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../medicinas/fixtures.dart';

void main() {
  late Directory dir;
  late FakeBackupExclusion backup;
  late SharedPreferences prefs;

  const borrador = Borrador(
    tema: QuejaTema.salud,
    hechos: 'Me negaron la cita con el cardiólogo',
    peticion: 'Que me asignen la cita',
  );

  Future<FileQuejasBorradores> store([
    Map<String, Object> saved = const {},
  ]) async {
    SharedPreferences.setMockInitialValues({...saved});
    prefs = await SharedPreferences.getInstance();
    return FileQuejasBorradores(
      directory: Directory('${dir.path}/quejas'),
      preferences: prefs,
      backup: backup,
    );
  }

  File file() => File('${dir.path}/quejas/borrador.json');

  setUp(() {
    dir = Directory.systemTemp.createTempSync('borrador');
    backup = FakeBackupExclusion();
  });

  tearDown(() => dir.deleteSync(recursive: true));

  test(
    'keeps the draft in a file left out of backups, never in preferences',
    () async {
      final borradores = await store();
      expect(await borradores.leer(), isNull);
      await borradores.guardar(borrador);
      expect(await borradores.leer(), borrador);
      expect(jsonDecode(file().readAsStringSync()), borrador.toJson());
      expect(backup.excluded, [file().path]);
      expect(prefs.getKeys(), isEmpty);
    },
  );

  test('borrar deletes the file', () async {
    final borradores = await store();
    await borradores.guardar(borrador);
    await borradores.borrar();
    expect(file().existsSync(), isFalse);
    expect(await borradores.leer(), isNull);
  });

  test('borrar with no draft does nothing', () async {
    final borradores = await store();
    await borradores.borrar();
    expect(file().existsSync(), isFalse);
  });

  test(
    'moves a draft saved in preferences to the file once and forgets the key',
    () async {
      final borradores = await store({
        borradorKey: jsonEncode(borrador.toJson()),
      });
      expect(await borradores.leer(), borrador);
      expect(prefs.containsKey(borradorKey), isFalse);
      expect(jsonDecode(file().readAsStringSync()), borrador.toJson());
      expect(backup.excluded, [file().path]);
      expect(await borradores.leer(), borrador);
    },
  );

  test(
    'a draft already in the file wins and the old key is still removed',
    () async {
      final borradores = await store();
      await borradores.guardar(borrador);
      final other = jsonEncode({
        'tema': 'banco',
        'hechos': 'a',
        'peticion': 'b',
      });
      SharedPreferences.setMockInitialValues({borradorKey: other});
      prefs = await SharedPreferences.getInstance();
      final again = FileQuejasBorradores(
        directory: Directory('${dir.path}/quejas'),
        preferences: prefs,
        backup: backup,
      );
      expect(await again.leer(), borrador);
      expect(prefs.containsKey(borradorKey), isFalse);
    },
  );

  test('an unreadable draft in preferences is dropped', () async {
    final borradores = await store({borradorKey: '{nope'});
    expect(await borradores.leer(), isNull);
    expect(prefs.containsKey(borradorKey), isFalse);
    expect(file().existsSync(), isFalse);
  });

  test('reads an unreadable file as no draft', () async {
    final borradores = await store();
    await borradores.guardar(borrador);
    file().writeAsStringSync('{nope');
    expect(await borradores.leer(), isNull);
  });
}
