import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mirador/src/medicinas/medicina_catalog.dart';
import 'package:mirador/src/medicinas/medicina_catalog_api.dart';
import 'package:mirador/src/medicinas/medicina_models.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fixtures.dart';

void main() {
  late Directory temp;
  late FakeMedicinaCatalogApi api;
  late FakeBackupExclusion exclusion;
  late SharedPreferences prefs;
  late DateTime now;

  setUp(() async {
    temp = Directory.systemTemp.createTempSync('mirador-catalog-');
    api = FakeMedicinaCatalogApi();
    exclusion = FakeBackupExclusion();
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    now = DateTime.utc(2026, 11, 29, 8);
  });

  tearDown(() => temp.deleteSync(recursive: true));

  StoredMedicinaCatalog build() => StoredMedicinaCatalog(
    api: api,
    directory: Directory('${temp.path}/medicamentos'),
    preferences: prefs,
    backupExclusion: exclusion,
    now: () => now,
    parse: (bytes) async => parseCatalog(bytes),
  );

  File catalogFile() => File('${temp.path}/medicamentos/catalogo.json');

  group('first run', () {
    test('has no stored catalog and downloads one', () async {
      final catalog = build();
      expect(await catalog.stored(), isNull);
      final refresh = await catalog.refresh();
      expect(refresh, isA<CatalogUpdated>());
      expect((refresh as CatalogUpdated).index.items, hasLength(4));
      expect(api.etags, [null]);
      expect(catalogFile().existsSync(), isTrue);
      expect(prefs.getString('mirador.medicinas.etag'), '"v1"');
      expect(prefs.getInt('mirador.medicinas.revisado'), isNotNull);
    });

    test('offline with nothing stored says so and stores nothing', () async {
      api.onFetch = (_) async => throw const CatalogOffline();
      final catalog = build();
      expect(await catalog.stored(), isNull);
      expect(await catalog.refresh(), isA<CatalogUnreachable>());
      expect(catalogFile().existsSync(), isFalse);
      expect(prefs.getInt('mirador.medicinas.revisado'), isNull);
    });

    test('a server error with nothing stored is a failure', () async {
      api.onFetch = (_) async => throw const CatalogServerError();
      final catalog = build();
      expect(await catalog.refresh(), isA<CatalogFailed>());
    });

    test(
      'a body that is not a catalog is a failure and stores nothing',
      () async {
        api.onFetch = (_) async => CatalogDownloaded(
          Uint8List.fromList(utf8.encode('[]')),
          etag: '"bad"',
        );
        final catalog = build();
        expect(await catalog.refresh(), isA<CatalogFailed>());
        expect(catalogFile().existsSync(), isFalse);
        expect(prefs.getString('mirador.medicinas.etag'), isNull);
      },
    );
  });

  group('once a day', () {
    test('does not ask the server again within 24 hours', () async {
      final catalog = build();
      await catalog.refresh();
      now = now.add(const Duration(hours: 23, minutes: 59));
      expect(await catalog.refresh(), isA<CatalogSkipped>());
      expect(api.etags, hasLength(1));
    });

    test('asks again after 24 hours with the stored ETag', () async {
      final catalog = build();
      await catalog.refresh();
      now = now.add(const Duration(hours: 24));
      api.onFetch = (_) async => const CatalogNotModified();
      await catalog.refresh();
      expect(api.etags, [null, '"v1"']);
    });

    test('a 304 keeps the file and counts as today\'s check', () async {
      final catalog = build();
      await catalog.refresh();
      final before = catalogFile().readAsBytesSync();
      now = now.add(const Duration(days: 2));
      api.onFetch = (_) async => const CatalogNotModified();
      expect(await catalog.refresh(), isA<CatalogUnchanged>());
      expect(catalogFile().readAsBytesSync(), before);
      expect(await catalog.refresh(), isA<CatalogSkipped>());
      expect(api.etags, hasLength(2));
    });

    test('a new catalog replaces the file and the ETag', () async {
      final catalog = build();
      await catalog.refresh();
      now = now.add(const Duration(days: 1));
      api.onFetch = (_) async =>
          CatalogDownloaded(catalogBytes([losartanJson]), etag: '"v2"');
      final refresh = await catalog.refresh();
      expect((refresh as CatalogUpdated).index.items, hasLength(1));
      expect(prefs.getString('mirador.medicinas.etag'), '"v2"');
      expect((await build().stored())!.items, hasLength(1));
    });
  });

  group('offline with a stored file', () {
    test('keeps working from the file', () async {
      await build().refresh();
      now = now.add(const Duration(days: 3));
      api.onFetch = (_) async => throw const CatalogOffline();
      final catalog = build();
      final stored = await catalog.stored();
      expect(stored!.search('losartan').items, hasLength(1));
      expect(await catalog.refresh(), isA<CatalogUnreachable>());
      expect(catalogFile().existsSync(), isTrue);
      expect((await build().stored())!.items, hasLength(4));
    });

    test('tries again next time because the day was not spent', () async {
      await build().refresh();
      now = now.add(const Duration(days: 3));
      api.onFetch = (_) async => throw const CatalogOffline();
      final catalog = build();
      await catalog.refresh();
      api.onFetch = (_) async => const CatalogNotModified();
      expect(await catalog.refresh(), isA<CatalogUnchanged>());
    });
  });

  group('a damaged file', () {
    test('is ignored and downloaded again without the ETag', () async {
      await build().refresh();
      catalogFile().writeAsStringSync('not json');
      now = now.add(const Duration(minutes: 5));
      final catalog = build();
      expect(await catalog.stored(), isNull);
      final refresh = await catalog.refresh();
      expect(refresh, isA<CatalogUpdated>());
      expect(api.etags.last, isNull);
    });
  });

  group('backup exclusion', () {
    test('excludes the catalog file after every write', () async {
      final catalog = build();
      await catalog.refresh();
      expect(exclusion.excluded, [catalogFile().path]);
      now = now.add(const Duration(days: 1));
      api.onFetch = (_) async =>
          CatalogDownloaded(catalogBytes([losartanJson]), etag: '"v2"');
      await catalog.refresh();
      expect(exclusion.excluded, [catalogFile().path, catalogFile().path]);
    });

    test('Android drops the catalog directory from every backup', () {
      final manifest = File(
        'android/app/src/main/AndroidManifest.xml',
      ).readAsStringSync();
      expect(
        manifest,
        contains('android:fullBackupContent="@xml/backup_rules"'),
      );
      expect(
        manifest,
        contains('android:dataExtractionRules="@xml/data_extraction_rules"'),
      );
      const rule = '<exclude domain="file" path="medicamentos/"';
      for (final name in ['backup_rules', 'data_extraction_rules']) {
        final xml = File(
          'android/app/src/main/res/xml/$name.xml',
        ).readAsStringSync();
        expect(xml, contains(rule));
      }
      final extraction = File(
        'android/app/src/main/res/xml/data_extraction_rules.xml',
      ).readAsStringSync();
      expect(extraction, contains('<cloud-backup>'));
      expect(extraction, contains('<device-transfer>'));
      expect(rule.allMatches(extraction), hasLength(2));
    });

    test('iOS sets isExcludedFromBackup through the app channel', () {
      final swift = File('ios/Runner/AppDelegate.swift').readAsStringSync();
      expect(swift, contains(platformBackupChannel));
      expect(swift, contains('isExcludedFromBackup'));
    });
  });
}
