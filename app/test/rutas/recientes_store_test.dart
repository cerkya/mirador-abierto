import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mirador/src/rutas/recientes_store.dart';

import '../medicinas/fixtures.dart' show FakeBackupExclusion;

void main() {
  late Directory dir;
  late FakeBackupExclusion backup;
  late FileRecientesRutasStore store;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('recientes');
    backup = FakeBackupExclusion();
    store = FileRecientesRutasStore(
      directory: Directory('${dir.path}/rutas'),
      backup: backup,
    );
  });

  tearDown(() => dir.deleteSync(recursive: true));

  group('recent destinations', () {
    test('kept as ids only in rutas/recientes.json, out of backups', () async {
      await store.guardar(['zonal-001A00', 'troncal-02000']);
      final file = File('${dir.path}/rutas/recientes.json');
      expect(jsonDecode(file.readAsStringSync()), [
        'zonal-001A00',
        'troncal-02000',
      ]);
      expect(backup.excluded, [file.path]);
      expect(await store.leer(), ['zonal-001A00', 'troncal-02000']);
    });

    test('a new destination goes first, once, and at most 5 stay', () {
      var ids = <String>[];
      for (final id in ['a', 'b', 'c', 'd', 'e', 'f']) {
        ids = conReciente(ids, id);
      }
      expect(ids, ['f', 'e', 'd', 'c', 'b']);
      expect(conReciente(ids, 'c'), ['c', 'f', 'e', 'd', 'b']);
    });

    test('a sitio id goes in the same file as the stop ids', () async {
      final ids = conReciente(['zonal-001A00'], 'osm-r10307846');
      await store.guardar(ids);
      final file = File('${dir.path}/rutas/recientes.json');
      expect(jsonDecode(file.readAsStringSync()), [
        'osm-r10307846',
        'zonal-001A00',
      ]);
      expect(await store.leer(), ['osm-r10307846', 'zonal-001A00']);
    });

    test('no file reads as no recents', () async {
      expect(await store.leer(), isEmpty);
    });

    test('a file of something else reads as no recents', () async {
      Directory('${dir.path}/rutas').createSync();
      File('${dir.path}/rutas/recientes.json').writeAsStringSync('{"a": 1}');
      expect(await store.leer(), isEmpty);
    });

    test('Borrar recientes leaves an empty list', () async {
      await store.guardar(['zonal-001A00']);
      await store.guardar(const []);
      expect(await store.leer(), isEmpty);
    });

    test('Android backup and device transfer leave out rutas/', () {
      final rules = File(
        'android/app/src/main/res/xml/backup_rules.xml',
      ).readAsStringSync();
      final extraction = File(
        'android/app/src/main/res/xml/data_extraction_rules.xml',
      ).readAsStringSync();
      const exclude = '<exclude domain="file" path="rutas/" />';
      expect(rules, contains(exclude));
      for (final section in ['cloud-backup', 'device-transfer']) {
        final body = RegExp(
          '<$section>(.*?)</$section>',
          dotAll: true,
        ).firstMatch(extraction)!.group(1)!;
        expect(body, contains(exclude), reason: section);
      }
    });
  });
}
