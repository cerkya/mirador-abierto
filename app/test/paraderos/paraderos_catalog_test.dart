import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mirador/src/paraderos/paradero.dart';
import 'package:mirador/src/paraderos/paraderos_api.dart';
import 'package:mirador/src/paraderos/paraderos_catalog.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes.dart';

void main() {
  late Directory directory;
  late SharedPreferences prefs;
  late FakeParaderosApi api;
  late DateTime now;
  late File file;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('mirador-paraderos-');
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    api = FakeParaderosApi();
    now = DateTime.utc(2026, 11, 29, 12);
    file = File('${directory.path}/paraderos/paraderos.json');
  });

  tearDown(() async {
    if (await directory.exists()) await directory.delete(recursive: true);
  });

  StoredParaderosCatalog catalog() => StoredParaderosCatalog(
    api: api,
    directory: Directory('${directory.path}/paraderos'),
    preferences: prefs,
    now: () => now,
    parse: parseParaderos,
  );

  Future<ParaderosResponse> download({String? etag = 'W/"v1"'}) async =>
      ParaderosDownloaded(stopsBody(), etag: etag);

  test('with nothing saved there is no stored list', () async {
    expect(await catalog().stored(), isNull);
  });

  test('the first refresh downloads, saves the file and the ETag', () async {
    api.onFetch = (_) => download();
    final result = await catalog().refresh();
    expect(result, isA<ParaderosUpdated>());
    expect((result as ParaderosUpdated).index.paraderos, hasLength(7));
    expect(await file.readAsBytes(), stopsBody());
    expect(prefs.getString('mirador.paraderos.etag'), 'W/"v1"');
    expect(
      prefs.getInt('mirador.paraderos.revisado'),
      now.millisecondsSinceEpoch,
    );
    expect(api.etags, [null]);
    expect(await Directory('${directory.path}/paraderos').list().length, 1);
  });

  test('a saved list is read back with no network at all', () async {
    api.onFetch = (_) => download();
    await catalog().refresh();
    api.onFetch = (_) async => throw const ParaderosOffline();
    final reopened = catalog();
    final index = await reopened.stored();
    expect(index!.paraderos, hasLength(7));
    expect(index.generado, DateTime.utc(2026, 11, 29, 7));
  });

  test('inside 24 hours it does not ask the server again', () async {
    api.onFetch = (_) => download();
    final c = catalog();
    await c.stored();
    await c.refresh();
    now = now.add(const Duration(hours: 23, minutes: 59));
    expect(await c.refresh(), isA<ParaderosSkipped>());
    expect(api.etags, hasLength(1));
  });

  test('a day later it asks with the ETag and a 304 keeps the file', () async {
    api.onFetch = (_) => download();
    final c = catalog();
    await c.refresh();
    now = now.add(const Duration(hours: 24));
    api.onFetch = (_) async => const ParaderosNotModified();
    final c2 = catalog();
    await c2.stored();
    expect(await c2.refresh(), isA<ParaderosUnchanged>());
    expect(api.etags.last, 'W/"v1"');
    expect(await file.readAsBytes(), stopsBody());
    expect(
      prefs.getInt('mirador.paraderos.revisado'),
      now.millisecondsSinceEpoch,
    );
    now = now.add(const Duration(hours: 2));
    expect(await c2.refresh(), isA<ParaderosSkipped>());
  });

  test('a day later with a changed list it replaces file and ETag', () async {
    api.onFetch = (_) => download();
    await catalog().refresh();
    now = now.add(const Duration(days: 1, minutes: 1));
    final changed = stopsBody(stops: [stopsJson.first]);
    api.onFetch = (_) async => ParaderosDownloaded(changed, etag: 'W/"v2"');
    final c = catalog();
    await c.stored();
    final result = await c.refresh();
    expect((result as ParaderosUpdated).index.paraderos, hasLength(1));
    expect(await file.readAsBytes(), changed);
    expect(prefs.getString('mirador.paraderos.etag'), 'W/"v2"');
  });

  test(
    'offline a day later keeps the old list and does not mark a check',
    () async {
      api.onFetch = (_) => download();
      await catalog().refresh();
      final checked = prefs.getInt('mirador.paraderos.revisado');
      now = now.add(const Duration(days: 3));
      api.onFetch = (_) async => throw const ParaderosOffline();
      final c = catalog();
      expect(await c.stored(), isNotNull);
      expect(await c.refresh(), isA<ParaderosUnreachable>());
      expect(prefs.getInt('mirador.paraderos.revisado'), checked);
      expect((await catalog().stored())!.paraderos, hasLength(7));
      api.onFetch = (_) => download();
      expect(await c.refresh(), isA<ParaderosUpdated>());
    },
  );

  test(
    'offline with nothing saved is unreachable and leaves no file',
    () async {
      api.onFetch = (_) async => throw const ParaderosOffline();
      expect(await catalog().refresh(), isA<ParaderosUnreachable>());
      expect(await file.exists(), isFalse);
      expect(prefs.getInt('mirador.paraderos.revisado'), isNull);
    },
  );

  test('a server error is a failure and keeps the saved list', () async {
    api.onFetch = (_) => download();
    await catalog().refresh();
    now = now.add(const Duration(days: 2));
    api.onFetch = (_) async => throw const ParaderosServerError();
    final c = catalog();
    await c.stored();
    expect(await c.refresh(), isA<ParaderosFailed>());
    expect(await file.readAsBytes(), stopsBody());
  });

  test('bytes that are not the file are refused and never saved', () async {
    api.onFetch = (_) async => ParaderosDownloaded(
      Uint8List.fromList('<html>'.codeUnits),
      etag: 'W/"bad"',
    );
    expect(await catalog().refresh(), isA<ParaderosFailed>());
    expect(await file.exists(), isFalse);
    expect(prefs.getString('mirador.paraderos.etag'), isNull);
  });

  test(
    'a corrupt saved file is treated as none and downloaded again',
    () async {
      await file.create(recursive: true);
      await file.writeAsString('{ not json');
      await prefs.setString('mirador.paraderos.etag', 'W/"old"');
      await prefs.setInt(
        'mirador.paraderos.revisado',
        now.millisecondsSinceEpoch,
      );
      api.onFetch = (_) => download(etag: 'W/"v9"');
      final c = catalog();
      expect(await c.stored(), isNull);
      expect(await c.refresh(), isA<ParaderosUpdated>());
      expect(api.etags, [null]);
      expect(prefs.getString('mirador.paraderos.etag'), 'W/"v9"');
    },
  );

  test('a missing file with a recent check still downloads', () async {
    await prefs.setInt(
      'mirador.paraderos.revisado',
      now.millisecondsSinceEpoch,
    );
    await prefs.setString('mirador.paraderos.etag', 'W/"gone"');
    api.onFetch = (_) => download();
    final c = catalog();
    expect(await c.stored(), isNull);
    expect(await c.refresh(), isA<ParaderosUpdated>());
    expect(api.etags, [null]);
  });

  test('a download without an ETag clears the old one', () async {
    await prefs.setString('mirador.paraderos.etag', 'W/"old"');
    api.onFetch = (_) => download(etag: null);
    await catalog().refresh();
    expect(prefs.getString('mirador.paraderos.etag'), isNull);
  });
}
