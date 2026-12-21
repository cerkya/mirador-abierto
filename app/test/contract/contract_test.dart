import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mirador/src/empresas/empresas_api.dart';
import 'package:mirador/src/hoy/dinero.dart';
import 'package:mirador/src/hoy/hoy_apis.dart';
import 'package:mirador/src/hoy/hoy_http.dart';
import 'package:mirador/src/lugares/sitio.dart';
import 'package:mirador/src/medicinas/medicina_catalog_api.dart';
import 'package:mirador/src/medicinas/medicina_models.dart';
import 'package:mirador/src/mercado/mercado_api.dart';
import 'package:mirador/src/obras/obras_api.dart';
import 'package:mirador/src/obras/plata.dart';
import 'package:mirador/src/paraderos/buses_api.dart';
import 'package:mirador/src/paraderos/ciclorrutas_api.dart';
import 'package:mirador/src/paraderos/geo.dart';
import 'package:mirador/src/paraderos/llegadas_api.dart';
import 'package:mirador/src/paraderos/novedades_api.dart';
import 'package:mirador/src/paraderos/paradero.dart';
import 'package:mirador/src/paraderos/paraderos_api.dart';
import 'package:mirador/src/rutas/rutas_api.dart';
import 'package:mirador/src/rutas/rutas_models.dart';

const _dir = 'test/contract';
const _sync = 'bash tool/sync_mirador_contract.sh';

Uint8List _bytes(String name) => File('$_dir/$name').readAsBytesSync();

List<Object?> _list(String name, String key) =>
    (jsonDecode(utf8.decode(_bytes(name))) as Map)[key] as List<Object?>;

http.Client _serving(String name) =>
    MockClient((_) async => http.Response.bytes(_bytes(name), 200));

Map<String, String> _sums() => {
  for (final line in File('$_dir/SHA256SUMS').readAsLinesSync())
    if (line.trim().isNotEmpty)
      line.split(RegExp(r'\s+'))[1]: line.split(' ')[0],
};

Future<String> _sha256(String path) async {
  final result = await Process.run('sha256sum', [
    path,
  ]).catchError((Object _) => Process.run('shasum', ['-a', '256', path]));
  return '${result.stdout}'.split(' ').first;
}

void main() {
  group('the fixtures are the API responses mirador wrote', () {
    test('every fixture matches its SHA256SUMS line', () async {
      final sums = _sums();
      expect(sums, isNotEmpty);
      for (final MapEntry(key: name, value: sum) in sums.entries) {
        expect(
          await _sha256('$_dir/$name'),
          sum,
          reason: '$name was edited by hand. Rerun $_sync instead.',
        );
      }
    });

    test('every fixture in the folder is listed in SHA256SUMS', () {
      final listed = _sums().keys.toSet();
      final present = {
        for (final f in Directory(_dir).listSync())
          if (f.path.endsWith('.json')) f.uri.pathSegments.last,
      };
      expect(
        present.difference(listed),
        isEmpty,
        reason: 'Fixtures come only from mirador through $_sync.',
      );
    });
  });

  group('GET /v1/plata', () {
    test('keeps the entity the SECOP left blank (entidad: null)', () async {
      final api = HttpObrasApi(client: _serving('plata.json'));

      final plata = await api.plata('Ibagué');

      final raw =
          (jsonDecode(utf8.decode(_bytes('plata.json'))) as Map)['plata']
              as Map;
      expect(plata, isNotNull);
      expect(plata!.ciudad, 'Ibagué');
      expect(plata.porTipo, hasLength((raw['porTipo'] as List).length));
      expect(plata.porEntidad, hasLength((raw['porEntidad'] as List).length));
      expect(
        plata.porEntidad.last,
        const PlataGrupo(nombre: entidadSinNombre, total: 4, contratos: 1),
      );
      expect(plata.mayores, hasLength((raw['mayores'] as List).length));
      expect(plata.mayores.last.entidad, isNull);
    });

    test('a town with no data is null, not an error', () async {
      final api = HttpObrasApi(client: _serving('plata.sin-datos.json'));

      expect(await api.plata('Nada'), isNull);
    });
  });

  group('GET /v1/obras', () {
    test('keeps every work, also those with empty optional fields', () async {
      final api = HttpObrasApi(client: _serving('obras.json'));

      final obras = await api.buscar('Ibagué');

      expect(obras, hasLength(_list('obras.json', 'resultados').length));
    });

    test('an empty answer is an empty list', () async {
      final api = HttpObrasApi(client: _serving('obras.vacia.json'));

      expect(await api.buscar('Nada'), isEmpty);
    });
  });

  group('GET /v1/empresas', () {
    test(
      'keeps every company, also those with empty optional fields',
      () async {
        final api = HttpEmpresasApi(client: _serving('empresas.json'));

        final empresas = await api.buscar('bancolombia');

        expect(
          empresas,
          hasLength(_list('empresas.json', 'resultados').length),
        );
      },
    );

    test('an empty answer is an empty list', () async {
      final api = HttpEmpresasApi(client: _serving('empresas.vacia.json'));

      expect(await api.buscar('nada'), isEmpty);
    });
  });

  group('GET /v1/empresas/:nit', () {
    test('reads the company, the verdict and every source', () async {
      final api = HttpEmpresasApi(client: _serving('empresas-nit.json'));

      final verificacion = await api.verificar('890903938');

      expect(verificacion.empresa?.nombre, 'BANCOLOMBIA S.A.');
      expect(
        verificacion.fuentes,
        hasLength(_list('empresas-nit.json', 'fuentes').length),
      );
    });

    test('a company in no registry still lists the sources', () async {
      final api = HttpEmpresasApi(
        client: _serving('empresas-nit.sin-registro.json'),
      );

      final verificacion = await api.verificar('900000000');

      expect(verificacion.empresa, isNull);
      expect(
        verificacion.fuentes,
        hasLength(_list('empresas-nit.sin-registro.json', 'fuentes').length),
      );
    });
  });

  group('GET /v1/precios', () {
    test('keeps every product, also those with empty prices', () async {
      final api = HttpMercadoApi(client: _serving('precios.json'));

      final boletin = await api.boletin();

      expect(boletin?.items, hasLength(_list('precios.json', 'items').length));
    });

    test('no bulletin yet is null', () async {
      final api = HttpMercadoApi(client: _serving('precios.sin-boletin.json'));

      expect(await api.boletin(), isNull);
    });
  });

  group('GET /v1/medicamentos/catalogo', () {
    test('reads the catalog the API serves', () async {
      final api = HttpMedicinaCatalogApi(
        client: _serving('medicamentos-catalogo.json'),
      );

      final response = await api.fetch();

      final index = parseCatalog((response as CatalogDownloaded).bytes);
      expect(index.items.first.producto, 'RYTMONORM® 300 MG TABLETAS');
      expect(index.generado, DateTime(2026, 11, 29));
    });

    test('an empty catalog parses to no items', () async {
      final api = HttpMedicinaCatalogApi(
        client: _serving('medicamentos-catalogo.vacio.json'),
      );

      final response = await api.fetch();

      expect(
        parseCatalog((response as CatalogDownloaded).bytes).items,
        isEmpty,
      );
    });
  });

  group('GET /v1/paraderos', () {
    test('keeps every stop, with and without an address', () async {
      final api = HttpParaderosApi(client: _serving('paraderos.json'));

      final response = await api.fetch();

      final index = await parseParaderos(
        (response as ParaderosDownloaded).bytes,
      );
      expect(
        index.paraderos,
        hasLength(_list('paraderos.json', 'paraderos').length),
      );
    });
  });

  group('GET /v1/paraderos/:id/llegadas', () {
    test('reads every live arrival as the API writes it', () async {
      final api = HttpLlegadasApi(client: _serving('paraderos-llegadas.json'));

      final llegadas = await api.fetch('troncal-09122');

      final raw = _list('paraderos-llegadas.json', 'llegadas');
      expect(llegadas, hasLength(raw.length));
      final primera = raw.first as Map;
      expect(llegadas.first.ruta, primera['ruta']);
      expect(llegadas.first.hacia, primera['hacia']);
      expect(llegadas.first.minutos, primera['minutos']);
      expect(
        llegadas.first.llega,
        DateTime.parse(primera['llega'] as String).toLocal(),
      );
    });
  });

  group('GET /v1/paraderos/:id/buses', () {
    test('reads every bus as the API writes it', () async {
      final api = HttpBusesApi(client: _serving('paraderos-buses.json'));

      final buses = await api.fetch('troncal-09122', 'D20');

      final raw = _list('paraderos-buses.json', 'buses');
      expect(buses, hasLength(raw.length));
      for (var i = 0; i < raw.length; i++) {
        final esperado = raw[i] as Map;
        final leido = buses[i];
        expect(leido.lat, esperado['lat']);
        expect(leido.lon, esperado['lon']);
        expect(leido.paradas, esperado['paradas']);
        expect(
          leido.actualizado,
          DateTime.parse(esperado['actualizado'] as String).toLocal(),
        );
      }
      expect(buses.map((b) => b.paradas), contains(isNull));
    });
  });

  group('GET /v1/paraderos/:id/novedades', () {
    test('reads every news item as the API writes it', () async {
      final api = HttpNovedadesApi(
        client: _serving('paraderos-novedades.json'),
      );

      final novedades = await api.fetch('troncal-09122');

      final raw = _list('paraderos-novedades.json', 'novedades');
      expect(novedades, hasLength(raw.length));
      for (var i = 0; i < raw.length; i++) {
        final esperada = raw[i] as Map;
        final leida = novedades[i];
        expect(leida.titulo, esperada['titulo']);
        expect(leida.detalle, esperada['detalle']);
        expect(leida.efecto, esperada['efecto']);
        expect(leida.rutas, esperada['rutas']);
        expect(
          leida.desde,
          DateTime.parse(esperada['desde'] as String).toLocal(),
        );
        expect(leida.hasta, switch (esperada['hasta']) {
          final String hasta => DateTime.parse(hasta).toLocal(),
          _ => null,
        });
      }
    });
  });

  group('GET /v1/dinero', () {
    test('reads the TRM, its last day and every modalidad', () async {
      final api = HttpDineroApi(client: _serving('dinero.json'));

      final response = await api.fetch();

      final dinero = await parseDinero((response as HoyFileDownloaded).bytes);
      final json = jsonDecode(utf8.decode(_bytes('dinero.json'))) as Map;
      final trm = json['trm'] as Map;
      expect(dinero.trm!.valor, trm['valor']);
      expect(
        dinero.trm!.vigenteHasta,
        DateTime.parse('${trm['vigenteHasta']}T00:00:00Z'),
      );
      expect(
        dinero.tasas!.modalidades,
        hasLength(((json['tasas'] as Map)['modalidades'] as List).length),
      );
    });

    test('the 503 body is not read as data', () {
      expect(
        parseDinero(_bytes('dinero.sin-fuente.json')),
        throwsFormatException,
      );
    });
  });

  group('GET /v1/ciclorrutas', () {
    test('reads every lane as lat,lon points in order', () async {
      final api = HttpCiclorrutasApi(client: _serving('ciclorrutas.json'));

      final response = await api.fetch();

      final red = await parseCiclorrutas((response as HoyFileDownloaded).bytes);
      final json = jsonDecode(utf8.decode(_bytes('ciclorrutas.json'))) as Map;
      final lineas = (json['ciclorrutas'] as List).cast<Map<String, Object?>>();
      expect(red.generado, DateTime.parse(json['generado'] as String));
      expect(red.lineas, hasLength(lineas.length));
      for (final (i, raw) in lineas.indexed) {
        expect(red.lineas[i].id, raw['id']);
        expect(red.lineas[i].puntos, [
          for (final c in (raw['coordenadas']! as List).cast<List<Object?>>())
            GeoPoint((c[1]! as num).toDouble(), (c[0]! as num).toDouble()),
        ]);
      }
    });
  });

  group('GET /v1/lugares', () {
    test('keeps every place with radio and alias only when sent', () async {
      final api = HttpLugaresApi(client: _serving('lugares.json'));

      final response = await api.fetch();

      final index = await parseSitios((response as HoyFileDownloaded).bytes);
      final json = jsonDecode(utf8.decode(_bytes('lugares.json'))) as Map;
      final lugares = (json['lugares'] as List).cast<Map<String, Object?>>();
      expect(index.generado, DateTime.parse(json['generado'] as String));
      expect(index.sitios, hasLength(lugares.length));
      for (final (i, raw) in lugares.indexed) {
        final sitio = index.sitios[i];
        expect(sitio.id, raw['id']);
        expect(sitio.nombre, raw['nombre']);
        expect(sitio.tipo, raw['tipo']);
        expect(sitio.punto.latitude, raw['lat']);
        expect(sitio.punto.longitude, raw['lon']);
        expect(sitio.radio, raw['radio'], reason: '${raw['id']} radio');
        expect(
          sitio.alias,
          raw['alias'] ?? isEmpty,
          reason: '${raw['id']} alias',
        );
      }
      expect(
        lugares.where(
          (l) => !l.containsKey('radio') && !l.containsKey('alias'),
        ),
        isNotEmpty,
        reason: 'a place with neither radio nor alias',
      );
      expect(
        lugares.where((l) => !l.containsKey('radio') && l.containsKey('alias')),
        isNotEmpty,
        reason: 'a place with alias only',
      );
      expect(
        lugares.where((l) => l.containsKey('radio') && l.containsKey('alias')),
        isNotEmpty,
        reason: 'a place with radio and alias',
      );
    });
  });

  group('GET /v1/fuentes', () {
    test('lists OpenStreetMap under ODbL 1.0', () {
      final osm = _list('fuentes.json', 'fuentes')
          .cast<Map<String, Object?>>()
          .where((f) => f['id'] == 'osm-lugares-bogota');

      expect(osm.single['licencia'], 'ODbL 1.0');
      expect(osm.single['url'], 'https://www.openstreetmap.org/copyright');
    });
  });

  group('GET /v1/rutas', () {
    test('reads every option and leg as the API writes them', () async {
      final api = HttpRutasApi(client: _serving('rutas.json'));

      final respuesta = await api.plan('troncal-07103', 'troncal-02000');

      final json = jsonDecode(utf8.decode(_bytes('rutas.json'))) as Map;
      final opciones = json['opciones'] as List;
      expect(respuesta.opciones, hasLength(opciones.length));
      final primera = opciones.first as Map;
      final tramos = primera['tramos'] as List;
      expect(respuesta.opciones.first.tramos, hasLength(tramos.length));
      expect(respuesta.opciones.first.transbordos, primera['transbordos']);
      expect(respuesta.opciones.first.caminata, primera['caminata']);
      final bus = respuesta.opciones.first.buses.first;
      final busJson =
          tramos.firstWhere((t) => (t as Map)['tipo'] == 'bus') as Map;
      expect(bus.ruta, busJson['ruta']);
      expect(bus.hacia, busJson['hacia']);
      expect(bus.sube.id, (busJson['sube'] as Map)['id']);
      expect(bus.paradas, busJson['paradas']);
      expect(respuesta.motivo, isNull);
    });

    test('an answer with no route says why', () async {
      final api = HttpRutasApi(client: _serving('rutas.sin-ruta.json'));

      final respuesta = await api.plan('troncal-07103', 'troncal-02000');

      expect(respuesta.opciones, isEmpty);
      expect(respuesta.motivo, RutasMotivo.sinRuta);
    });

    test('the 404 body means the stop is not covered', () {
      final api = HttpRutasApi(
        client: MockClient(
          (_) async => http.Response.bytes(
            _bytes('rutas.paradero-no-encontrado.json'),
            404,
          ),
        ),
      );

      expect(
        api.plan('zonal-XXX', 'troncal-02000'),
        throwsA(isA<RutasParaderoNoEncontrado>()),
      );
    });
  });
}
