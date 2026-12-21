import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mirador/src/lugares/sitio.dart';
import 'package:mirador/src/paraderos/device_location.dart';
import 'package:mirador/src/paraderos/geo.dart';
import 'package:mirador/src/paraderos/paradero.dart';
import 'package:mirador/src/paraderos/paraderos_catalog.dart';
import 'package:mirador/src/paraderos/paraderos_cubit.dart';
import 'package:mirador/src/rutas/rutas_api.dart';
import 'package:mirador/src/rutas/rutas_cubit.dart';
import 'package:mirador/src/rutas/rutas_models.dart';
import 'package:mirador/src/rutas/rutas_state.dart';
import 'package:mirador/src/rutas/rutas_vista.dart';

Map<String, Object?> stopJson(
  String id,
  String nombre,
  String tipo,
  double lat,
  double lon,
) => {'id': id, 'nombre': nombre, 'tipo': tipo, 'lat': lat, 'lon': lon};

const _m = 111195.08;
double norte(double lat, double metros) => lat + metros / _m;

Future<(ParaderosIndex, SitiosIndex)> archivo(
  double metros, {
  int? radio,
  String tipo = 'hospital',
}) async {
  final stops = await parseParaderos(
    utf8.encode(
      jsonEncode({
        'generado': '2026-12-10T08:00:00.000Z',
        'paraderos': [stopJson('zonal-1', 'Parada Uno', 'zonal', 4.6, -74.1)],
      }),
    ),
  );
  final sitios = await parseSitios(
    utf8.encode(
      jsonEncode({
        'generado': '2026-12-10T08:00:00.000Z',
        'lugares': [
          {
            'id': 'osm-n1',
            'nombre': 'Lugar Prueba',
            'tipo': tipo,
            'lat': norte(4.6, metros),
            'lon': -74.1,
            'radio': ?radio,
          },
        ],
      }),
    ),
  );
  return (stops, sitios);
}

final base = DateTime.utc(2026, 12, 10, 21, 20);
final llega = DateTime.utc(2026, 12, 10, 22, 10);
final ahora = DateTime.utc(2026, 12, 10, 21, 0);

RutaOpcion opcionJ23(ParadaRuta sube, ParadaRuta baja) => RutaOpcion(
  sale: base,
  llega: llega,
  transbordos: 0,
  caminata: 0,
  tramos: [TramoBus(ruta: 'J23', sube: sube, baja: baja, paradas: 10)],
);

void main() {
  test('just under 160 m shows no walk minutes; just over does', () async {
    final (stops, sitios) = await archivo(159.9);
    final fila = stops.searchPlaces('lugar', sitios: sitios).single;
    expect(fila.minutosAPie, isNull);
    final (stops2, sitios2) = await archivo(160.1);
    final fila2 = stops2.searchPlaces('lugar', sitios: sitios2).single;
    expect(fila2.minutosAPie, 2);
  });

  test('just under 1,200 m is not far; just over is', () async {
    final (stops, sitios) = await archivo(1199.9);
    final fila = stops.searchPlaces('lugar', sitios: sitios).single;
    expect(fila.lejos, isFalse);
    final (stops2, sitios2) = await archivo(1200.1);
    final fila2 = stops2.searchPlaces('lugar', sitios: sitios2).single;
    expect(fila2.lejos, isTrue);
  });

  test('just under 2,000 m is still listed; just over is not', () async {
    final (stops, sitios) = await archivo(1999.9);
    expect(stops.searchPlaces('lugar', sitios: sitios), hasLength(1));
    final (stops2, sitios2) = await archivo(2000.1);
    expect(stops2.searchPlaces('lugar', sitios: sitios2), isEmpty);
  });

  test('a walk of 159.9 m adds no walk line in the results', () {
    final portal = Paradero(
      id: 'troncal-02000',
      nombre: 'Portal Norte',
      tipo: ParaderoTipo.troncal,
      punto: const GeoPoint(4.754623, -74.046045),
    );
    final stops = ParaderosIndex(paraderos: [portal]);
    final junto = Sitio(
      id: 'osm-n1',
      nombre: 'Lugar Prueba',
      tipo: 'hospital',
      punto: GeoPoint(
        portal.punto.latitude - 159.9 / 111194.9,
        portal.punto.longitude,
      ),
    );
    final vistas = opcionesAlcanzables(
      [
        opcionJ23(
          ParadaRuta(id: 'z-1', nombre: 'Calle 72', hora: base),
          ParadaRuta(id: 'troncal-02000', nombre: 'Portal Norte', hora: llega),
        ),
      ],
      ahora: ahora,
      desde: portal,
      hasta: portal,
      hastaSitio: junto,
      index: stops,
    );
    final pasos = vistas.single.pasos.map((p) => (p.tipo, p.lugar)).toList();
    expect(pasos, [
      (PasoTipo.sube, 'Calle 72'),
      (PasoTipo.baja, 'Portal Norte'),
      (PasoTipo.llega, 'Lugar Prueba'),
    ]);
  });

  test(
    'with no places file the planner opens, plans and lists stops',
    () async {
      final stops = await parseParaderos(
        utf8.encode(
          jsonEncode({
            'generado': '2026-12-10T08:00:00.000Z',
            'paraderos': [
              stopJson('zonal-1', 'Parada Uno', 'zonal', 4.6, -74.1),
              stopJson('zonal-2', 'Estación Dos', 'zonal', 4.7, -74.05),
            ],
          }),
        ),
      );
      final paraderos = ParaderosCubit(
        _FakeParaderosCatalog(stops),
        const _NoLocation(),
        now: () => ahora,
      );
      await paraderos.start();
      var called = 0;
      final rutas = RutasCubit(
        paraderos: paraderos,
        api: _CountingApi(() {
          called++;
          return const RutasRespuesta(
            opciones: [],
            motivo: RutasMotivo.sinRuta,
          );
        }),
        sitios: ValueNotifier<SitiosIndex?>(null),
        sitiosEstado: ValueNotifier<SitiosEstado>(SitiosEstado.sinDatos),
        now: () => ahora,
      );
      addTearDown(paraderos.close);
      addTearDown(rutas.close);
      await rutas.prepare();
      expect(rutas.state.disponible, isTrue);
      await rutas.abrir();
      rutas.escribir('parada');
      final porNombre = rutas.state.encontrados;
      expect(porNombre.map((l) => l.paradero.nombre), ['Parada Uno']);
      expect(porNombre.single.sitio, isNull);
      rutas.escribir('parada uno');
      final fila = rutas.state.encontrados.single;
      expect(fila.sitio, isNull);
      expect(fila.paradero.id, 'zonal-1');
      await rutas.elegir(fila.paradero);
      await pumpEventQueue();
      expect(called, 0);
      expect(rutas.state.editando, RutasCampo.desde);
      rutas.escribir('estacion dos');
      await rutas.elegir(rutas.state.encontrados.single.paradero);
      await pumpEventQueue();
      expect(called, 1);
      expect(rutas.state.paso, RutasPaso.sinRuta);
    },
  );
}

class _CountingApi implements RutasApi {
  _CountingApi(this.onPlan);

  final RutasRespuesta Function() onPlan;

  @override
  Future<RutasRespuesta> plan(String desde, String hasta) async => onPlan();
}

class _NoLocation implements DeviceLocation {
  const _NoLocation();

  @override
  Future<LocationAccess> request() async => LocationAccess.denied;

  @override
  Future<LocationAccess> check() async => LocationAccess.denied;

  @override
  Future<GeoPoint?> current() async => null;

  @override
  Future<void> openSettings() async {}
}

class _FakeParaderosCatalog implements ParaderosCatalog {
  _FakeParaderosCatalog(this.index);

  final ParaderosIndex index;

  @override
  Future<ParaderosIndex?> stored() async => index;

  @override
  Future<ParaderosRefresh> refresh() async => ParaderosUnchanged();
}
