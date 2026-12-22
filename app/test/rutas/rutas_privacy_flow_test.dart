import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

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
import 'package:mirador/src/rutas/rutas_cubit.dart';
import 'package:mirador/src/rutas/rutas_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

const base = 'https://api-mirador.cerkya.com';

const lugares = [
  {
    'id': 'mirador-zona-t',
    'nombre': 'Zona T',
    'tipo': 'interes',
    'lat': 4.6677,
    'lon': -74.054,
  },
  {
    'id': 'osm-n7661777476',
    'nombre': 'Chapinero',
    'tipo': 'barrio',
    'lat': 4.636585,
    'lon': -74.06502,
    'alias': ['UPZ Chapinero'],
  },
  {
    'id': 'osm-r10307846',
    'nombre': 'Universidad Nacional de Colombia',
    'tipo': 'universidad',
    'lat': 4.637826,
    'lon': -74.084724,
    'radio': 600,
    'alias': ['la nacho', 'unal'],
  },
];

const stops = [
  ('troncal-07009', 'Calle 72', 'troncal', 4.6575, -74.06),
  ('troncal-02000', 'Portal Norte', 'troncal', 4.754623, -74.046045),
  ('zonal-461A05', 'Estación Corferias', 'zonal', 4.6339, -74.0878),
  (
    'zonal-198A00',
    'Fundación Oftalmológica Nacional',
    'zonal',
    4.6367,
    -74.0655,
  ),
  ('zonal-296A00', 'Parque León de Greiff', 'zonal', 4.6672, -74.055),
  ('zonal-BD-005A', 'Universidad Javeriana', 'zonal', 4.6286, -74.0648),
];

const persona = GeoPoint(4.65812, -74.06023);

const secretos = [
  'osm-',
  'mirador-zona-t',
  'Universidad Nacional',
  'universidad',
  'Zona',
  'zona t',
  'zona+t',
  'zona%20t',
  'zona-t',
  'Chapinero',
  'chapinero',
  'nacho',
  'unal',
  'UPZ',
  'zz',
  'secreto',
  '4.637826',
  '74.084724',
  '4.6677',
  '74.054',
  '4.636585',
  '74.06502',
  '4.65812',
  '74.06023',
  'lat',
  'lon',
  'radio',
  'alias',
  'nombre',
  'sitio',
  'lugar=',
  'q=',
  'texto',
];

double metros(double lat1, double lon1, double lat2, double lon2) {
  double rad(double g) => g * math.pi / 180;
  final h =
      math.pow(math.sin(rad(lat2 - lat1) / 2), 2) +
      math.cos(rad(lat1)) *
          math.cos(rad(lat2)) *
          math.pow(math.sin(rad(lon2 - lon1) / 2), 2);
  return 2 * 6371008.8 * math.asin(math.sqrt(h));
}

String masCercano(double lat, double lon) {
  var id = '';
  var d = double.infinity;
  for (final s in stops) {
    final m = metros(lat, lon, s.$4, s.$5);
    if (m < d) {
      d = m;
      id = s.$1;
    }
  }
  return id;
}

final rutasBody = {
  'fuente': 'horario',
  'generado': '2026-12-10T21:00:00.000Z',
  'opciones': [
    {
      'sale': '2026-12-10T21:21:00.000Z',
      'llega': '2026-12-10T21:50:00.000Z',
      'transbordos': 0,
      'caminata': 0,
      'tramos': [
        {
          'tipo': 'bus',
          'ruta': 'J23',
          'servicio': 'troncal',
          'hacia': 'Portal Norte',
          'sube': {
            'id': 'troncal-07009',
            'nombre': 'Calle 72',
            'hora': '2026-12-10T21:21:00.000Z',
          },
          'baja': {
            'id': 'zonal-461A05',
            'nombre': 'Estación Corferias',
            'hora': '2026-12-10T21:50:00.000Z',
          },
          'paradas': 10,
        },
      ],
    },
  ],
};

class _Backup implements BackupExclusion {
  final excluded = <String>[];

  @override
  Future<void> exclude(String path) async => excluded.add(path);
}

class _Location implements DeviceLocation {
  const _Location(this.access, this.point);

  final LocationAccess access;
  final GeoPoint? point;

  @override
  Future<LocationAccess> request() async => access;

  @override
  Future<LocationAccess> check() async => access;

  @override
  Future<GeoPoint?> current() async => point;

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

Future<ParaderosIndex> stopsIndex() => parseParaderos(
  utf8.encode(
    jsonEncode({
      'generado': '2026-12-10T08:00:00.000Z',
      'paraderos': [
        for (final s in stops)
          {'id': s.$1, 'nombre': s.$2, 'tipo': s.$3, 'lat': s.$4, 'lon': s.$5},
      ],
    }),
  ),
);

void sinSecretos(String texto, String donde) {
  for (final s in secretos) {
    expect(texto, isNot(contains(s)), reason: '«$s» in $donde: $texto');
  }
}

Future<void> esperarQue(bool Function() listo) async {
  for (var i = 0; i < 500 && !listo(); i++) {
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
}

void main() {
  late Directory lugaresDir;
  late Directory rutasDir;
  late SharedPreferences prefs;
  late List<http.Request> captured;
  late List<String> logs;
  late DebugPrintCallback originalPrint;
  final lugaresBytes = utf8.encode(
    jsonEncode({'generado': '2026-12-13T08:30:00.000Z', 'lugares': lugares}),
  );

  setUp(() async {
    lugaresDir = Directory.systemTemp.createTempSync('probe-lugares');
    rutasDir = Directory(
      '${Directory.systemTemp.createTempSync('probe-app').path}/rutas',
    );
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    captured = [];
    logs = [];
    originalPrint = debugPrint;
    debugPrint = (message, {wrapWidth}) => logs.add(message ?? '');
  });

  tearDown(() {
    debugPrint = originalPrint;
    lugaresDir.deleteSync(recursive: true);
    rutasDir.parent.deleteSync(recursive: true);
  });

  http.Client cliente({bool offline = false, bool notModified = false}) =>
      MockClient((request) async {
        captured.add(request);
        if (offline) throw const SocketException('offline');
        if (request.url.path == '/v1/rutas') {
          return http.Response(
            jsonEncode(rutasBody),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        if (request.url.path == '/v1/lugares') {
          if (notModified) return http.Response('', 304);
          return http.Response.bytes(
            lugaresBytes,
            200,
            headers: {'etag': 'W/"l1"'},
          );
        }
        return http.Response('{}', 404);
      });

  ArchivoSitios archivo(http.Client client, {DateTime Function()? now}) =>
      ArchivoSitios(
        StoredCatalog<SitiosIndex>(
          name: 'lugares',
          fetch: HttpLugaresApi(client: client).fetch,
          directory: lugaresDir,
          preferences: prefs,
          parse: parseSitios,
          now: now,
        ),
      );

  List<http.Request> planes() => [
    for (final r in captured)
      if (r.url.path == '/v1/rutas') r,
  ];

  test('search, a sitio at both ends, swap and retry send two stop ids, '
      'once per plan, and nothing else', () async {
    final printed = <String>[];
    await runZoned(
      () async {
        final client = cliente();
        final places = archivo(client);
        await places.cargar();
        await esperarQue(() => places.estado.value == SitiosEstado.listo);
        expect(places.estado.value, SitiosEstado.listo);

        final index = await stopsIndex();
        final paraderos = ParaderosCubit(
          _Catalog(index),
          const _Location(LocationAccess.granted, persona),
          now: () => DateTime.utc(2026, 12, 10, 21),
        );
        await paraderos.start();
        await pumpEventQueue();
        final backup = _Backup();
        final rutas = RutasCubit(
          paraderos: paraderos,
          api: HttpRutasApi(client: client),
          recientes: FileRecientesRutasStore(
            directory: rutasDir,
            backup: backup,
          ),
          sitios: places.sitios,
          sitiosEstado: places.estado,
          now: () => DateTime.utc(2026, 12, 10, 21),
        );
        addTearDown(paraderos.close);
        addTearDown(rutas.close);

        await rutas.prepare();
        await rutas.abrir();
        await pumpEventQueue();
        final delTelefono = masCercano(persona.latitude, persona.longitude);
        expect(delTelefono, 'troncal-07009');
        expect(rutas.state.desde?.id, delTelefono);
        expect(rutas.state.persona, persona);
        expect(planes(), isEmpty, reason: 'opening the planner asks nothing');

        for (final texto in [
          'z',
          'zz',
          'zz secreto',
          'zz secreto 4.65812 -74.06023',
          'chapinero',
          'universidad',
          'la nacho',
        ]) {
          rutas.escribir(texto);
          await pumpEventQueue();
        }
        expect(planes(), isEmpty, reason: 'typing asks nothing');
        expect(captured, hasLength(1), reason: 'only the places file so far');

        final unal = rutas.state.encontrados.firstWhere(
          (l) => l.sitio?.id == 'osm-r10307846',
        );
        final paraUnal = masCercano(4.637826, -74.084724);
        expect(paraUnal, 'zonal-461A05');
        expect(unal.paradero.id, paraUnal);
        await rutas.elegir(unal.paradero, sitio: unal.sitio);
        await pumpEventQueue();
        expect(rutas.state.paso, RutasPaso.listo);
        expect(rutas.state.hastaSitio?.id, 'osm-r10307846');
        expect(planes(), hasLength(1));
        expect(
          planes().last.url.toString(),
          '$base/v1/rutas?desde=$delTelefono&hasta=$paraUnal',
        );

        rutas.editar(RutasCampo.desde);
        rutas.escribir('zona t');
        final zonaT = rutas.state.encontrados.firstWhere(
          (l) => l.sitio?.id == 'mirador-zona-t',
        );
        final paraZonaT = masCercano(4.6677, -74.054);
        expect(paraZonaT, 'zonal-296A00');
        await rutas.elegir(zonaT.paradero, sitio: zonaT.sitio);
        await pumpEventQueue();
        expect(rutas.state.desdeSitio?.id, 'mirador-zona-t');
        expect(rutas.state.persona, isNull);
        expect(planes(), hasLength(2));
        expect(
          planes().last.url.toString(),
          '$base/v1/rutas?desde=$paraZonaT&hasta=$paraUnal',
        );

        await rutas.intercambiar();
        await pumpEventQueue();
        expect(planes(), hasLength(3));
        expect(
          planes().last.url.toString(),
          '$base/v1/rutas?desde=$paraUnal&hasta=$paraZonaT',
        );
        await rutas.reintentar();
        await pumpEventQueue();
        expect(planes(), hasLength(4));
        expect(planes().last.url, planes()[2].url);

        rutas.editar(RutasCampo.hasta);
        rutas.escribir('chapinero');
        final barrio = rutas.state.encontrados.firstWhere(
          (l) => l.sitio?.id == 'osm-n7661777476',
        );
        await rutas.elegir(barrio.paradero, sitio: barrio.sitio);
        await pumpEventQueue();
        expect(planes(), hasLength(5));
        expect(
          planes().last.url.toString(),
          '$base/v1/rutas?desde=$paraUnal'
          '&hasta=${masCercano(4.636585, -74.06502)}',
        );

        expect(captured, hasLength(6));
        final ids = {for (final s in stops) s.$1};
        for (final r in captured) {
          expect(r.method, 'GET');
          expect(r.bodyBytes, isEmpty, reason: '${r.url}');
          expect(r.url.hasFragment, isFalse);
          expect(r.url.userInfo, isEmpty);
          expect(r.url.origin, base);
          if (r.url.path == '/v1/rutas') {
            expect(r.url.queryParametersAll.keys.toList(), ['desde', 'hasta']);
            expect(r.url.queryParametersAll['desde'], hasLength(1));
            expect(r.url.queryParametersAll['hasta'], hasLength(1));
            expect(ids, contains(r.url.queryParameters['desde']));
            expect(ids, contains(r.url.queryParameters['hasta']));
            expect(r.headers, isEmpty, reason: 'the app sets no header');
          } else {
            expect(r.url.toString(), '$base/v1/lugares');
            expect(r.url.hasQuery, isFalse);
            expect(r.headers, isEmpty, reason: 'first download: no header');
          }
          sinSecretos(
            [
              r.url.toString().replaceFirst('$base/v1/lugares', ''),
              jsonEncode(r.headers),
              utf8.decode(r.bodyBytes),
            ].join('\n'),
            'request ${r.url.path}',
          );
        }

        final file = File('${rutasDir.path}/recientes.json');
        expect(jsonDecode(file.readAsStringSync()), [
          'osm-n7661777476',
          'osm-r10307846',
        ]);
        expect(backup.excluded.toSet(), {file.path});
        expect(
          [for (final f in lugaresDir.listSync()) f.path.split('/').last],
          ['lugares.json'],
        );
        expect(
          File('${lugaresDir.path}/lugares.json').readAsBytesSync(),
          lugaresBytes,
          reason: 'the file is the server bytes, nothing added',
        );
        expect(prefs.getKeys(), {
          'mirador.lugares.etag',
          'mirador.lugares.revisado',
        });
        expect(prefs.getString('mirador.lugares.etag'), 'W/"l1"');
      },
      zoneSpecification: ZoneSpecification(
        print: (self, parent, zone, line) => printed.add(line),
      ),
    );
    sinSecretos([...logs, ...printed].join('\n'), 'logs');
    expect(printed, isEmpty, reason: 'nothing printed');
    expect(logs, isEmpty, reason: 'nothing logged');
  });

  test('the places request: bare the first time, nothing within a day, '
      'only If-None-Match after it, readable offline', () async {
    var reloj = DateTime.utc(2026, 12, 13, 9);
    final primero = archivo(cliente(), now: () => reloj);
    await primero.cargar();
    await esperarQue(() => primero.sitios.value != null);
    expect(primero.sitios.value!.sitios, hasLength(3));
    expect(captured, hasLength(1));
    expect(captured.single.url.toString(), '$base/v1/lugares');
    expect(captured.single.headers, isEmpty);
    expect(captured.single.bodyBytes, isEmpty);

    reloj = reloj.add(const Duration(hours: 23, minutes: 59));
    final segundo = archivo(cliente(), now: () => reloj);
    await segundo.cargar();
    await esperarQue(() => segundo.estado.value != SitiosEstado.cargando);
    expect(segundo.estado.value, SitiosEstado.listo);
    expect(captured, hasLength(1), reason: 'no request within a day');

    reloj = reloj.add(const Duration(minutes: 1));
    final tercero = archivo(cliente(notModified: true), now: () => reloj);
    await tercero.cargar();
    await esperarQue(
      () =>
          captured.length == 2 && tercero.estado.value != SitiosEstado.cargando,
    );
    expect(tercero.estado.value, SitiosEstado.listo);
    expect(tercero.sitios.value!.sitios, hasLength(3));
    expect(captured, hasLength(2));
    expect(captured.last.url.toString(), '$base/v1/lugares');
    expect(captured.last.headers, {'If-None-Match': 'W/"l1"'});
    expect(captured.last.bodyBytes, isEmpty);

    reloj = reloj.add(const Duration(days: 9));
    final sinRed = archivo(cliente(offline: true), now: () => reloj);
    await sinRed.cargar();
    await esperarQue(
      () =>
          captured.length == 3 && sinRed.estado.value != SitiosEstado.cargando,
    );
    expect(
      sinRed.estado.value,
      SitiosEstado.listo,
      reason: 'stale: no message',
    );
    expect(sinRed.sitios.value!.sitios, hasLength(3));
    expect(captured.last.headers, {'If-None-Match': 'W/"l1"'});

    File(
      '${lugaresDir.path}/lugares.json',
    ).writeAsStringSync('{"lugares": nope');
    final roto = archivo(cliente(), now: () => reloj);
    await roto.cargar();
    await esperarQue(
      () => captured.length == 4 && roto.estado.value != SitiosEstado.cargando,
    );
    expect(roto.estado.value, SitiosEstado.listo);
    expect(captured.last.headers, isEmpty, reason: 'no ETag for a lost copy');
    for (final r in captured) {
      expect(r.url.toString(), '$base/v1/lugares');
      expect(r.method, 'GET');
    }
    expect(logs, isEmpty);
  });

  test('an unreadable recents file logs no id', () async {
    rutasDir.createSync(recursive: true);
    File(
      '${rutasDir.path}/recientes.json',
    ).writeAsStringSync('["osm-r10307846", "zz secreto" nope');
    final ids = await FileRecientesRutasStore(
      directory: rutasDir,
      backup: _Backup(),
    ).leer();
    expect(ids, isEmpty);
    expect(logs, ['[rutas] unreadable file: FormatException']);
  });

  group('on the phone', () {
    test('recents live in rutas/, which every backup rule excludes', () {
      final main = File('lib/main.dart').readAsStringSync();
      expect(
        main.replaceAll(RegExp(r'\s+'), ' '),
        contains(
          r'recientesRutas: FileRecientesRutasStore( '
          r"directory: Directory('${support.path}/rutas'), )",
        ),
      );
      expect(main, contains('getApplicationSupportDirectory()'));
      final store = File(
        'lib/src/rutas/recientes_store.dart',
      ).readAsStringSync();
      expect(store, contains("File('\${directory.path}/recientes.json')"));
      expect(store, contains('await backup.exclude(_file.path);'));
      const regla = '<exclude domain="file" path="rutas/" />';
      final full = File(
        'android/app/src/main/res/xml/backup_rules.xml',
      ).readAsStringSync();
      expect(full, contains('<full-backup-content>'));
      expect(full, contains(regla));
      final extraction = File(
        'android/app/src/main/res/xml/data_extraction_rules.xml',
      ).readAsStringSync();
      final cloud = RegExp(
        r'<cloud-backup>(.*?)</cloud-backup>',
        dotAll: true,
      ).firstMatch(extraction)![1]!;
      final transfer = RegExp(
        r'<device-transfer>(.*?)</device-transfer>',
        dotAll: true,
      ).firstMatch(extraction)![1]!;
      expect(cloud, contains(regla));
      expect(transfer, contains(regla));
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
    });

    test('no analytics event and no log line in the planner or places code', () {
      final llamada = RegExp(
        r'\.capture\(|IAnalyticsService|Posthog|Crashlytics|recordError|'
        r'\bprint\(|debugPrint\(|developer\.log|\blog\(|stderr|stdout',
      );
      final hallazgos = <String>[];
      final archivos = [
        ...Directory('lib/src/rutas').listSync(recursive: true),
        ...Directory('lib/src/lugares').listSync(recursive: true),
        ...Directory('lib/src/paraderos').listSync(recursive: true),
        File('lib/src/hoy/hoy_http.dart'),
        File('lib/src/hoy/hoy_apis.dart'),
        File('lib/src/hoy/stored_catalog.dart'),
      ].whereType<File>().where((f) => f.path.endsWith('.dart'));
      for (final f in archivos) {
        final lineas = f.readAsLinesSync();
        for (final linea in lineas) {
          if (llamada.hasMatch(linea)) {
            hallazgos.add('${f.path}: ${linea.trim()}');
          }
        }
      }
      expect(hallazgos, [
        'lib/src/rutas/recientes_store.dart: '
            r"debugPrint('[rutas] unreadable file: ${e.runtimeType}');",
      ]);

      final eventos = <String>[];
      for (final f
          in Directory('lib')
              .listSync(recursive: true)
              .whereType<File>()
              .where((f) => f.path.endsWith('.dart'))) {
        final texto = f.readAsStringSync();
        for (final m in RegExp(
          r"\.capture\(\s*'([^']+)',\s*properties:\s*\{([^}]*)\}",
        ).allMatches(texto)) {
          eventos.add(
            '${f.path}: ${m[1]} {${m[2]!.replaceAll(RegExp(r'\s+'), ' ').trim()}}',
          );
        }
      }
      eventos.sort();
      expect(eventos, [
        'lib/src/analitica/te_sirvio.dart: te_sirvio '
            "{'pantalla': widget.pantalla, 'respuesta': yes ? 'si' : 'no'}",
        "lib/src/shell/mirador_shell.dart: tab_opened {'tab': tab.name}",
      ]);
    });

    test('only two files of the planner and places code build a request', () {
      final red = RegExp(
        r'\bhttp\.|Uri\.parse|Uri\(|\.replace\(queryParameters|HttpClient|WebSocket|Socket\b',
      );
      final conRed = <String>{};
      for (final dir in ['lib/src/rutas', 'lib/src/lugares']) {
        for (final f
            in Directory(dir)
                .listSync(recursive: true)
                .whereType<File>()
                .where((f) => f.path.endsWith('.dart'))) {
          if (red.hasMatch(f.readAsStringSync())) conRed.add(f.path);
        }
      }
      expect(conRed, {'lib/src/rutas/rutas_api.dart'});
      final api = File('lib/src/rutas/rutas_api.dart').readAsStringSync();
      expect(
        api.replaceAll(RegExp(r'\s+'), ' '),
        contains(
          "Uri.parse( '\$baseUrl/v1/rutas', ).replace("
          "queryParameters: {'desde': desde, 'hasta': hasta});",
        ),
      );
      expect(
        api,
        contains('response = await _client.get(uri).timeout(timeout);'),
      );
    });
  });
}
