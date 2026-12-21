import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mirador/src/hoy/hoy_apis.dart';
import 'package:mirador/src/hoy/stored_catalog.dart';
import 'package:mirador/src/lugares/archivo_sitios.dart';
import 'package:mirador/src/lugares/sitio.dart';
import 'package:mirador/src/medicinas/medicina_catalog.dart';
import 'package:mirador/src/paraderos/device_location.dart';
import 'package:mirador/src/paraderos/geo.dart';
import 'package:mirador/src/paraderos/paradero.dart';
import 'package:mirador/src/paraderos/paraderos_catalog.dart';
import 'package:mirador/src/paraderos/paraderos_cubit.dart';
import 'package:mirador/src/rutas/recientes_store.dart';
import 'package:mirador/src/rutas/rutas_api.dart';
import 'package:mirador/src/rutas/rutas_copy.dart';
import 'package:mirador/src/rutas/rutas_cubit.dart';
import 'package:mirador/src/rutas/rutas_models.dart';
import 'package:mirador/src/rutas/rutas_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

const gradoM = 111195.08;

Map<String, Object?> stopJson(
  String id,
  String nombre,
  double lat,
  double lon,
) => {
  'id': id,
  'nombre': nombre,
  'tipo': id.startsWith('troncal') ? 'troncal' : 'zonal',
  'lat': lat,
  'lon': lon,
};

final stopsDeHoy = [
  stopJson('troncal-07009', 'Calle 72', 4.6575, -74.06),
  stopJson('troncal-02000', 'Portal Norte', 4.754623, -74.046045),
  stopJson('zonal-461A05', 'Estación Corferias', 4.6339, -74.0878),
  stopJson('zonal-900A00', 'Parada Lejana', 4.5, -74.2),
];

final stopsDeManana = [
  ...stopsDeHoy,
  stopJson('troncal-07107', 'Universidad Nacional', 4.6375, -74.0843),
];

const unal = {
  'id': 'osm-r10307846',
  'nombre': 'Universidad Nacional de Colombia',
  'tipo': 'universidad',
  'lat': 4.637826,
  'lon': -74.084724,
  'radio': 600,
  'alias': ['la nacho', 'unal'],
};
const zonaT = {
  'id': 'mirador-zona-t',
  'nombre': 'Zona T',
  'tipo': 'interes',
  'lat': 4.6677,
  'lon': -74.054,
};

Uint8List lugaresBody(List<Map<String, Object?>> lugares) => utf8.encode(
  jsonEncode({'generado': '2026-12-13T08:30:00.000Z', 'lugares': lugares}),
);

Future<ParaderosIndex> indexDe(List<Map<String, Object?>> stops) =>
    parseParaderos(utf8.encode(jsonEncode({'paraderos': stops})));

class _Backup implements BackupExclusion {
  final excluded = <String>[];

  @override
  Future<void> exclude(String path) async => excluded.add(path);
}

class _SinUbicacion implements DeviceLocation {
  const _SinUbicacion();

  @override
  Future<LocationAccess> request() async => LocationAccess.denied;

  @override
  Future<LocationAccess> check() async => LocationAccess.denied;

  @override
  Future<GeoPoint?> current() async => null;

  @override
  Future<void> openSettings() async {}
}

class _Catalog implements ParaderosCatalog {
  _Catalog(this.index);

  final ParaderosIndex index;

  @override
  Future<ParaderosIndex?> stored() async => index;

  @override
  Future<ParaderosRefresh> refresh() async => ParaderosUnchanged();
}

class _Api implements RutasApi {
  final pedidos = <(String, String)>[];

  @override
  Future<RutasRespuesta> plan(String desde, String hasta) async {
    pedidos.add((desde, hasta));
    return const RutasRespuesta(opciones: [], motivo: RutasMotivo.sinRuta);
  }
}

Future<void> esperarQue(bool Function() listo) async {
  for (var i = 0; i < 500 && !listo(); i++) {
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
}

void main() {
  late Directory dir;
  late SharedPreferences prefs;
  final ahora = DateTime.utc(2026, 12, 10, 21);

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('probe-s4');
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
  });

  tearDown(() => dir.deleteSync(recursive: true));

  ArchivoSitios archivo(http.Client client, {DateTime Function()? now}) =>
      ArchivoSitios(
        StoredCatalog<SitiosIndex>(
          name: 'lugares',
          fetch: HttpLugaresApi(client: client).fetch,
          directory: Directory('${dir.path}/lugares'),
          preferences: prefs,
          parse: parseSitios,
          now: now,
        ),
      );

  Future<(RutasCubit, ParaderosCubit, _Api)> planner({
    required ValueListenable<SitiosIndex?> sitios,
    ValueListenable<SitiosEstado>? estado,
    List<Map<String, Object?>>? stops,
    RecientesRutasStore? recientes,
  }) async {
    final paraderos = ParaderosCubit(
      _Catalog(await indexDe(stops ?? stopsDeHoy)),
      const _SinUbicacion(),
      now: () => ahora,
    );
    await paraderos.start();
    final api = _Api();
    final rutas = RutasCubit(
      paraderos: paraderos,
      api: api,
      recientes: recientes,
      sitios: sitios,
      sitiosEstado: estado,
      now: () => ahora,
    );
    addTearDown(() async {
      await rutas.close();
      await paraderos.close();
    });
    await rutas.prepare();
    return (rutas, paraderos, api);
  }

  group('the planner without the places file', () {
    test('offline first start: it opens, lists stops, plans, says the list '
        'is not there; back online it lists places', () async {
      var offline = true;
      final requests = <http.Request>[];
      final client = MockClient((request) async {
        requests.add(request);
        if (offline) throw const SocketException('offline');
        return http.Response.bytes(
          lugaresBody([unal, zonaT]),
          200,
          headers: {'etag': 'W/"l1"'},
        );
      });
      final places = archivo(client);
      expect(places.estado.value, SitiosEstado.cargando);
      await places.cargar();
      await esperarQue(() => places.estado.value == SitiosEstado.sinDatos);
      expect(places.sitios.value, isNull);
      expect(places.estado.value, SitiosEstado.sinDatos);

      final (rutas, _, api) = await planner(
        sitios: places.sitios,
        estado: places.estado,
      );
      expect(rutas.state.disponible, isTrue);
      expect(rutas.state.sitios, SitiosEstado.sinDatos);
      await rutas.abrir();
      expect(rutasBuscarVacioDe(rutas.state.sitios), [
        'Escribe una estación, un paradero o un cruce. Por ejemplo: Portal '
            'Norte, o calle 72 con 11.',
        'Aún no pudimos bajar la lista de lugares. Con conexión, se baja sola.',
      ]);
      rutas.escribir('la nacho');
      expect(rutas.state.encontrados, isEmpty);
      expect(
        rutasSinCoincidencia(rutas.state.texto, rutas.state.sitios),
        'No encontramos “la nacho”. La lista de lugares aún no está en tu '
        'teléfono: conéctate a internet y vuelve a intentar, o busca una '
        'estación, un paradero o un cruce.',
      );
      rutas.escribir('portal');
      final fila = rutas.state.encontrados.single;
      expect(fila.sitio, isNull);
      await rutas.elegir(fila.paradero);
      rutas.escribir('calle 72');
      await rutas.elegir(rutas.state.encontrados.single.paradero);
      await pumpEventQueue();
      expect(api.pedidos, [('troncal-07009', 'troncal-02000')]);

      offline = false;
      rutas.editar(RutasCampo.hasta);
      rutas.escribir('la nacho');
      expect(rutas.state.encontrados, isEmpty);
      await places.cargar();
      await esperarQue(() => rutas.state.sitios == SitiosEstado.listo);
      expect(places.estado.value, SitiosEstado.listo);
      expect(rutas.state.sitios, SitiosEstado.listo);
      expect(
        [for (final l in rutas.state.encontrados) l.sitio?.id],
        ['osm-r10307846'],
        reason: 'the list being typed fills in when the file arrives',
      );
      expect(requests, hasLength(2));
      for (final r in requests) {
        expect(r.url.toString(), 'https://api-mirador.cerkya.com/v1/lugares');
        expect(r.headers, isEmpty);
      }
    });

    test('the 503 before the first import reads as not downloaded', () async {
      final places = archivo(
        MockClient(
          (_) async => http.Response('{"error":"lugares_unavailable"}', 503),
        ),
      );
      await places.cargar();
      await esperarQue(() => places.estado.value == SitiosEstado.sinDatos);
      expect(places.estado.value, SitiosEstado.sinDatos);
      final (rutas, _, _) = await planner(
        sitios: places.sitios,
        estado: places.estado,
      );
      expect(rutas.state.disponible, isTrue);
    });

    test(
      'while the first download runs the copy says nothing of places',
      () async {
        final respuesta = Completer<http.Response>();
        final places = archivo(MockClient((_) => respuesta.future));
        unawaited(places.cargar());
        await pumpEventQueue();
        final (rutas, _, _) = await planner(
          sitios: places.sitios,
          estado: places.estado,
        );
        expect(rutas.state.disponible, isTrue);
        expect(rutas.state.sitios, SitiosEstado.cargando);
        expect(rutasBuscarVacioDe(rutas.state.sitios), [
          'Escribe una estación, un paradero o un cruce. Por ejemplo: Portal '
              'Norte, o calle 72 con 11.',
        ]);
        await rutas.abrir();
        rutas.escribir('zona');
        expect(rutas.state.encontrados, isEmpty);
        respuesta.complete(
          http.Response.bytes(lugaresBody([unal, zonaT]), 200),
        );
        await esperarQue(() => rutas.state.sitios == SitiosEstado.listo);
        expect(rutas.state.sitios, SitiosEstado.listo);
        expect(rutas.state.encontrados.single.sitio?.id, 'mirador-zona-t');
      },
    );

    test(
      'a places file that is not JSON leaves the planner as it was',
      () async {
        final places = archivo(
          MockClient((_) async => http.Response('<html>502</html>', 200)),
        );
        await places.cargar();
        await esperarQue(() => places.estado.value == SitiosEstado.sinDatos);
        expect(places.sitios.value, isNull);
        expect(places.estado.value, SitiosEstado.sinDatos);
        expect(File('${dir.path}/lugares/lugares.json').existsSync(), isFalse);
      },
    );

    test('main.dart keeps the file with StoredCatalog, parsed off the main '
        'isolate, and loads it at start and on resume', () {
      final main = File(
        'lib/main.dart',
      ).readAsStringSync().replaceAll(RegExp(r'\s+'), ' ');
      expect(
        main,
        contains(
          'final lugares = ArchivoSitios( StoredCatalog<SitiosIndex>( '
          "name: 'lugares', fetch: HttpLugaresApi().fetch, "
          r"directory: Directory('${support.path}/lugares'), "
          'preferences: preferences, '
          'parse: (bytes) => compute(parseSitios, bytes), ), );',
        ),
      );
      expect(
        main,
        contains('unawaited(lugares.cargar()); lugares.seguirAlVolver();'),
      );
      expect(
        main,
        contains('sitios: lugares.sitios, sitiosEstado: lugares.estado,'),
      );
    });
  });

  group('recents', () {
    late Directory rutasDir;
    late _Backup backup;

    setUp(() {
      rutasDir = Directory('${dir.path}/rutas');
      backup = _Backup();
    });

    FileRecientesRutasStore store() =>
        FileRecientesRutasStore(directory: rutasDir, backup: backup);

    File archivoRecientes() => File('${rutasDir.path}/recientes.json');

    test('a sitio is stored by its id in the same recientes.json', () async {
      final sitios = ValueNotifier<SitiosIndex?>(
        await parseSitios(lugaresBody([unal, zonaT])),
      );
      final (rutas, _, api) = await planner(sitios: sitios, recientes: store());
      await rutas.abrir();
      rutas.escribir('portal');
      await rutas.elegir(rutas.state.encontrados.single.paradero);
      rutas.editar(RutasCampo.hasta);
      rutas.escribir('unal');
      final fila = rutas.state.encontrados.single;
      await rutas.elegir(fila.paradero, sitio: fila.sitio);
      expect(jsonDecode(archivoRecientes().readAsStringSync()), [
        'osm-r10307846',
        'troncal-02000',
      ]);
      expect(backup.excluded.toSet(), {archivoRecientes().path});
      expect(
        [
          for (final l in rutas.state.recientes)
            l.sitio?.nombre ?? l.paradero.nombre,
        ],
        ['Universidad Nacional de Colombia', 'Portal Norte'],
      );
      rutas.editar(RutasCampo.hasta);
      rutas.escribir('zona t');
      await rutas.elegir(
        rutas.state.encontrados.single.paradero,
        sitio: rutas.state.encontrados.single.sitio,
      );
      rutas.editar(RutasCampo.hasta);
      rutas.escribir('la nacho');
      await rutas.elegir(
        rutas.state.encontrados.single.paradero,
        sitio: rutas.state.encontrados.single.sitio,
      );
      expect(jsonDecode(archivoRecientes().readAsStringSync()), [
        'osm-r10307846',
        'mirador-zona-t',
        'troncal-02000',
      ]);
      expect(api.pedidos, isEmpty, reason: '«Desde» is still empty');
    });

    test('the next start shows the sitio by name and one tap plans to its '
        'nearest stop as of now', () async {
      rutasDir.createSync(recursive: true);
      archivoRecientes().writeAsStringSync('["osm-r10307846","troncal-02000"]');
      final sitios = ValueNotifier<SitiosIndex?>(
        await parseSitios(lugaresBody([unal, zonaT])),
      );
      final (rutas, _, api) = await planner(
        sitios: sitios,
        recientes: store(),
        stops: stopsDeManana,
      );
      final chip = rutas.state.recientes.first;
      expect(chip.sitio?.nombre, 'Universidad Nacional de Colombia');
      expect(chip.paradero.id, 'troncal-07107');
      await rutas.abrir(hasta: chip.paradero, sitio: chip.sitio);
      expect(rutas.state.hastaSitio?.id, 'osm-r10307846');
      expect(rutas.state.hasta?.id, 'troncal-07107');
      rutas.escribir('calle 72');
      await rutas.elegir(rutas.state.encontrados.single.paradero);
      await pumpEventQueue();
      expect(api.pedidos, [('troncal-07009', 'troncal-07107')]);
      expect(jsonDecode(archivoRecientes().readAsStringSync()), [
        'osm-r10307846',
        'troncal-02000',
      ]);
    });

    test('an id that does not resolve is hidden, never deleted, and shows '
        'again when it resolves', () async {
      rutasDir.createSync(recursive: true);
      const guardado = '["osm-r10307846","osm-gone","troncal-02000"]';
      archivoRecientes().writeAsStringSync(guardado);
      final sitios = ValueNotifier<SitiosIndex?>(null);
      final (rutas, _, _) = await planner(sitios: sitios, recientes: store());
      expect(
        [for (final l in rutas.state.recientes) l.sitio?.id ?? l.paradero.id],
        ['troncal-02000'],
      );
      expect(archivoRecientes().readAsStringSync(), guardado);

      await rutas.abrir();
      rutas.escribir('calle 72');
      await rutas.elegir(rutas.state.encontrados.single.paradero);
      expect(jsonDecode(archivoRecientes().readAsStringSync()), [
        'troncal-07009',
        'osm-r10307846',
        'osm-gone',
        'troncal-02000',
      ]);

      sitios.value = await parseSitios(lugaresBody([unal, zonaT]));
      expect(
        [for (final l in rutas.state.recientes) l.sitio?.id ?? l.paradero.id],
        ['troncal-07009', 'osm-r10307846', 'troncal-02000'],
      );
      expect(jsonDecode(archivoRecientes().readAsStringSync()), [
        'troncal-07009',
        'osm-r10307846',
        'osm-gone',
        'troncal-02000',
      ]);
    });

    test('a sitio whose nearest stop is now over 2,000 m away is hidden, '
        'not deleted', () async {
      rutasDir.createSync(recursive: true);
      const guardado = '["osm-r10307846","troncal-02000"]';
      archivoRecientes().writeAsStringSync(guardado);
      final sitios = ValueNotifier<SitiosIndex?>(
        await parseSitios(lugaresBody([unal])),
      );
      final (rutas, _, _) = await planner(
        sitios: sitios,
        recientes: store(),
        stops: [
          stopJson('troncal-02000', 'Portal Norte', 4.754623, -74.046045),
          stopJson('zonal-900A00', 'Parada Lejana', 4.5, -74.2),
        ],
      );
      expect(
        [for (final l in rutas.state.recientes) l.sitio?.id ?? l.paradero.id],
        ['troncal-02000'],
      );
      expect(archivoRecientes().readAsStringSync(), guardado);
    });

    test(
      '«Borrar recientes» is the only thing that empties the file',
      () async {
        rutasDir.createSync(recursive: true);
        archivoRecientes().writeAsStringSync('["osm-gone","osm-r10307846"]');
        final sitios = ValueNotifier<SitiosIndex?>(null);
        final (rutas, _, _) = await planner(sitios: sitios, recientes: store());
        expect(rutas.state.recientes, isEmpty);
        await rutas.borrarRecientes();
        expect(archivoRecientes().readAsStringSync(), '[]');
      },
    );
  });
}
