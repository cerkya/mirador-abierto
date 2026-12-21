import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mirador/src/hoy/hoy_apis.dart';
import 'package:mirador/src/hoy/stored_catalog.dart';
import 'package:mirador/src/lugares/archivo_sitios.dart';
import 'package:mirador/src/lugares/sitio.dart';
import 'package:mirador/src/paraderos/geo.dart';
import 'package:shared_preferences/shared_preferences.dart';

typedef _Refresh = ({CatalogRefresh status, SitiosIndex? value});

class _Catalog implements Catalog<SitiosIndex> {
  _Catalog({this.copia, required this.alRefrescar});

  SitiosIndex? copia;
  final Future<_Refresh> Function() alRefrescar;
  int lecturas = 0;
  int refrescos = 0;

  @override
  Future<SitiosIndex?> stored() async {
    lecturas++;
    return copia;
  }

  @override
  Future<_Refresh> refresh() {
    refrescos++;
    return alRefrescar();
  }
}

SitiosIndex _index(String nombre) => SitiosIndex(
  sitios: [
    Sitio(
      id: 'osm-n1',
      nombre: nombre,
      tipo: 'barrio',
      punto: const GeoPoint(4.63, -74.06),
    ),
  ],
);

_Refresh _r(CatalogRefresh status, [SitiosIndex? value]) =>
    (status: status, value: value);

Future<void> _cuando(Listenable cambia, bool Function() listo) async {
  if (listo()) return;
  final hecho = Completer<void>();
  void mirar() {
    if (listo() && !hecho.isCompleted) hecho.complete();
  }

  cambia.addListener(mirar);
  await hecho.future.timeout(const Duration(seconds: 5));
  cambia.removeListener(mirar);
}

void main() {
  final guardado = _index('Chapinero');
  final nuevo = _index('Teusaquillo');

  test('starts as cargando with no index', () {
    final archivo = ArchivoSitios(
      _Catalog(alRefrescar: () async => _r(CatalogRefresh.skipped)),
    );

    expect(archivo.sitios.value, isNull);
    expect(archivo.estado.value, SitiosEstado.cargando);
  });

  test('a stored copy is listo before the refresh answers', () async {
    final pendiente = Completer<_Refresh>();
    final catalog = _Catalog(
      copia: guardado,
      alRefrescar: () => pendiente.future,
    );
    final archivo = ArchivoSitios(catalog);

    await archivo.cargar();

    expect(archivo.sitios.value, same(guardado));
    expect(archivo.estado.value, SitiosEstado.listo);
    expect(catalog.refrescos, 1);
    expect(pendiente.isCompleted, isFalse);
  });

  group('with no stored copy', () {
    Future<ArchivoSitios> cargado(_Refresh refresh) async {
      final archivo = ArchivoSitios(_Catalog(alRefrescar: () async => refresh));
      await archivo.cargar();
      await pumpEventQueue();
      return archivo;
    }

    test('a download makes it listo', () async {
      final archivo = await cargado(_r(CatalogRefresh.updated, nuevo));

      expect(archivo.sitios.value, same(nuevo));
      expect(archivo.estado.value, SitiosEstado.listo);
    });

    test('an offline phone makes it sinDatos', () async {
      final archivo = await cargado(_r(CatalogRefresh.unreachable));

      expect(archivo.sitios.value, isNull);
      expect(archivo.estado.value, SitiosEstado.sinDatos);
    });

    test('a failed download makes it sinDatos', () async {
      final archivo = await cargado(_r(CatalogRefresh.failed));

      expect(archivo.sitios.value, isNull);
      expect(archivo.estado.value, SitiosEstado.sinDatos);
    });

    test('an unchanged or skipped answer stays cargando', () async {
      for (final status in [CatalogRefresh.unchanged, CatalogRefresh.skipped]) {
        final archivo = await cargado(_r(status));

        expect(archivo.sitios.value, isNull, reason: '$status');
        expect(archivo.estado.value, SitiosEstado.cargando, reason: '$status');
      }
    });

    test('a load while the check runs starts no second one', () async {
      final pendiente = Completer<_Refresh>();
      final catalog = _Catalog(alRefrescar: () => pendiente.future);
      final archivo = ArchivoSitios(catalog);

      await archivo.cargar();
      await archivo.cargar();

      expect(catalog.lecturas, 1);
      expect(catalog.refrescos, 1);
      pendiente.complete(_r(CatalogRefresh.updated, nuevo));
      await pumpEventQueue();
      expect(archivo.estado.value, SitiosEstado.listo);
    });

    test('a later load tries again and can download', () async {
      var respuesta = _r(CatalogRefresh.unreachable);
      final catalog = _Catalog(alRefrescar: () async => respuesta);
      final archivo = ArchivoSitios(catalog);
      await archivo.cargar();
      await pumpEventQueue();
      expect(archivo.estado.value, SitiosEstado.sinDatos);

      respuesta = _r(CatalogRefresh.updated, nuevo);
      await archivo.cargar();
      await pumpEventQueue();

      expect(catalog.refrescos, 2);
      expect(archivo.sitios.value, same(nuevo));
      expect(archivo.estado.value, SitiosEstado.listo);
    });
  });

  testWidgets('coming back to the app after an offline start downloads it', (
    tester,
  ) async {
    var respuesta = _r(CatalogRefresh.unreachable);
    final catalog = _Catalog(alRefrescar: () async => respuesta);
    final archivo = ArchivoSitios(catalog)..seguirAlVolver();
    addTearDown(archivo.dejarDeSeguir);
    await tester.runAsync(() async {
      await archivo.cargar();
      await pumpEventQueue();
    });
    expect(archivo.estado.value, SitiosEstado.sinDatos);

    respuesta = _r(CatalogRefresh.updated, nuevo);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.runAsync(pumpEventQueue);

    expect(catalog.refrescos, 2);
    expect(archivo.sitios.value, same(nuevo));
    expect(archivo.estado.value, SitiosEstado.listo);
  });

  group('with a stored copy', () {
    Future<ArchivoSitios> cargado(_Refresh refresh) async {
      final archivo = ArchivoSitios(
        _Catalog(copia: guardado, alRefrescar: () async => refresh),
      );
      await archivo.cargar();
      await pumpEventQueue();
      return archivo;
    }

    test('a failed or offline refresh keeps the copy listo', () async {
      for (final status in [
        CatalogRefresh.failed,
        CatalogRefresh.unreachable,
      ]) {
        final archivo = await cargado(_r(status));

        expect(archivo.sitios.value, same(guardado), reason: '$status');
        expect(archivo.estado.value, SitiosEstado.listo, reason: '$status');
      }
    });

    test('a download replaces the copy', () async {
      final archivo = await cargado(_r(CatalogRefresh.updated, nuevo));

      expect(archivo.sitios.value, same(nuevo));
      expect(archivo.estado.value, SitiosEstado.listo);
    });

    test('a second load reads nothing again', () async {
      final catalog = _Catalog(
        copia: guardado,
        alRefrescar: () async => _r(CatalogRefresh.skipped),
      );
      final archivo = ArchivoSitios(catalog);
      await archivo.cargar();
      await pumpEventQueue();

      await archivo.cargar();

      expect(catalog.lecturas, 1);
      expect(catalog.refrescos, 1);
    });
  });

  test(
    'the file kept by StoredCatalog is listo offline the next time',
    () async {
      final dir = Directory.systemTemp.createTempSync('lugares');
      addTearDown(() => dir.deleteSync(recursive: true));
      SharedPreferences.setMockInitialValues({});
      final preferences = await SharedPreferences.getInstance();
      final body = utf8.encode(
        jsonEncode({
          'generado': '2026-12-13T08:30:00.000Z',
          'lugares': [
            {
              'id': 'osm-n7661777476',
              'nombre': 'Chapinero',
              'tipo': 'barrio',
              'lat': 4.636585,
              'lon': -74.06502,
            },
          ],
        }),
      );
      var online = true;
      final client = MockClient((_) async {
        if (!online) throw http.ClientException('offline');
        return http.Response.bytes(body, 200, headers: {'etag': 'W/"l1"'});
      });
      var ahora = DateTime.utc(2026, 12, 11, 8);
      StoredCatalog<SitiosIndex> catalog() => StoredCatalog<SitiosIndex>(
        name: 'lugares',
        fetch: HttpLugaresApi(client: client).fetch,
        directory: dir,
        preferences: preferences,
        parse: parseSitios,
        now: () => ahora,
      );

      final primera = ArchivoSitios(catalog());
      await primera.cargar();
      await _cuando(primera.sitios, () => primera.sitios.value != null);
      expect(primera.estado.value, SitiosEstado.listo);

      online = false;
      ahora = ahora.add(const Duration(days: 3));
      final segunda = ArchivoSitios(catalog());
      await segunda.cargar();
      await pumpEventQueue();

      expect(segunda.sitios.value!.sitios.single.nombre, 'Chapinero');
      expect(segunda.estado.value, SitiosEstado.listo);
    },
  );
}
