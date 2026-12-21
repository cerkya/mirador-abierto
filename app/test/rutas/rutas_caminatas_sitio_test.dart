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
import 'package:mirador/src/rutas/rutas_copy.dart';
import 'package:mirador/src/rutas/rutas_cubit.dart';
import 'package:mirador/src/rutas/rutas_models.dart';
import 'package:mirador/src/rutas/rutas_state.dart';
import 'package:mirador/src/rutas/rutas_vista.dart';

const gradoM = 111195.08;
const latA = 4.6, latX = 4.65, lon = -74.1;
const latH = latX + 222 / gradoM;

DateTime t(int h, int m, [int s = 0]) => DateTime.utc(2026, 12, 10, h, m, s);
final ahora = t(21, 0);

Paradero stop(String id, String nombre, double lat) => Paradero(
  id: id,
  nombre: nombre,
  tipo: id.startsWith('troncal') ? ParaderoTipo.troncal : ParaderoTipo.zonal,
  punto: GeoPoint(lat, lon),
);

final a = stop('troncal-A', 'Estación A', latA);
final x = stop('zonal-X', 'Paradero X', latX);
final h = stop('zonal-H', 'Paradero H', latH);
final index = ParaderosIndex(paraderos: [a, x, h]);

Sitio sitio(double metros, {String tipo = 'hospital', int? radio}) => Sitio(
  id: 'osm-n1',
  nombre: 'Clínica del Norte',
  tipo: tipo,
  punto: GeoPoint(latX + metros / gradoM, lon),
  radio: radio,
);

RutaOpcion bus({
  String? bajaId = 'zonal-X',
  String bajaNombre = 'Paradero X',
  int sube = 20,
  int baja = 40,
  int? caminaAlFinal,
  String caminaHasta = 'Paradero H',
  String? caminaHastaId = 'zonal-H',
}) => RutaOpcion(
  sale: t(21, sube),
  llega: t(21, baja + (caminaAlFinal ?? 0)),
  transbordos: 0,
  caminata: caminaAlFinal ?? 0,
  tramos: [
    TramoBus(
      ruta: 'J23',
      sube: ParadaRuta(
        id: 'troncal-A',
        nombre: 'Estación A',
        hora: t(21, sube),
      ),
      baja: ParadaRuta(id: bajaId, nombre: bajaNombre, hora: t(21, baja)),
      paradas: 9,
    ),
    if (caminaAlFinal != null)
      TramoCaminar(
        minutos: caminaAlFinal,
        hasta: ParadaRuta(id: caminaHastaId, nombre: caminaHasta),
      ),
  ],
);

OpcionVista vista(RutaOpcion o, Sitio? s, {Paradero? hasta}) =>
    opcionesAlcanzables(
      [o],
      ahora: ahora,
      desde: a,
      hasta: hasta ?? h,
      index: index,
      hastaSitio: s,
    ).single;

List<String> lineas(OpcionVista v) => [
  for (final p in v.pasos)
    switch (p.tipo) {
      PasoTipo.camina => caminaTexto(p).replaceAll(' ', ' '),
      PasoTipo.sube => 'Sube en ${p.lugar}',
      PasoTipo.baja => 'Bájate en ${p.lugar}',
      PasoTipo.llega => 'Llegas a ${p.lugar}',
    },
];

void main() {
  test('the fixture is what the comments say', () {
    expect(haversineMeters(x.punto, h.punto), closeTo(222, 0.5));
    final s = sitio(400);
    expect(haversineMeters(x.punto, s.punto), closeTo(400, 0.5));
    expect(haversineMeters(h.punto, s.punto), closeTo(178, 0.5));
    expect(index.lugarDeSitio(s)!.paradero.id, 'zonal-H');
  });

  group('«Hasta» a sitio with a walk', () {
    test('after «Bájate en X»: one walk line, then «Llegas a», at the '
        'alighting time plus N; totals include it', () {
      final v = vista(bus(), sitio(400));
      expect(lineas(v), [
        'Sube en Estación A',
        'Bájate en Paradero X',
        'Camina unos 5 min hasta Clínica del Norte',
        'Llegas a Clínica del Norte',
      ]);
      expect(v.llegada, t(21, 45));
      expect(v.pasos.last.hora, t(21, 45));
      expect(v.totalMinutos, 25);
      expect(v.caminata, 5);
      expect(v.inicio, t(21, 20));
      expect(v.salDesdeTi, isFalse);
      expect(
        lineaDetalle(v).replaceAll(' ', ' '),
        'Sin transbordos · 5 min a pie',
      );
      expect(
        pasoHablado(v.pasos[2], 3, 4),
        'Paso 3 de 4. Camina unos 5 minutos hasta Clínica del Norte.',
      );
      expect(pasoHablado(v.pasos[3], 4, 4), startsWith('Paso 4 de 4.'));
      expect(
        pasoHablado(v.pasos[3], 4, 4),
        endsWith('Llegas a Clínica del Norte.'),
      );
      expect(
        opcionLeida(v),
        contains('Camina unos 5 minutos hasta Clínica del Norte.'),
      );
      expect(opcionLeida(v), contains('5 minutos a pie.'));
    });

    test('a trailing walk leg from the API is replaced, not added', () {
      final v = vista(bus(caminaAlFinal: 3), sitio(400));
      expect(lineas(v), [
        'Sube en Estación A',
        'Bájate en Paradero X',
        'Camina unos 5 min hasta Clínica del Norte',
        'Llegas a Clínica del Norte',
      ]);
      expect(v.llegada, t(21, 45), reason: 'alighting 21:40 plus 5');
      expect(v.caminata, 5, reason: 'the API 3 min go, the 5 min come');
      expect(v.totalMinutos, 25);
    });

    test('a campus gets the walk only for the metres beyond its radio', () {
      final v = vista(bus(), sitio(900, tipo: 'universidad', radio: 600));
      expect(lineas(v)[2], 'Camina unos 4 min hasta Clínica del Norte');
      expect(v.llegada, t(21, 44));
      expect(v.caminata, 4);
    });

    test('161 m is a walk of 2 min; 159 m is none', () {
      final con = vista(bus(), sitio(161));
      expect(lineas(con)[2], 'Camina unos 2 min hasta Clínica del Norte');
      expect(con.llegada, t(21, 42));
      final sin = vista(bus(), sitio(159));
      expect(lineas(sin), [
        'Sube en Estación A',
        'Bájate en Paradero X',
        'Llegas a Clínica del Norte',
      ]);
      expect(sin.llegada, t(21, 40));
      expect(sin.caminata, 0);
    });

    test('options sort by the arrival that includes the walk', () {
      final lejos = bus(sube: 20, baja: 40);
      final cerca = bus(
        sube: 22,
        baja: 43,
        bajaId: 'zonal-H',
        bajaNombre: 'Paradero H',
      );
      final s = sitio(700);
      final vs = opcionesAlcanzables(
        [lejos, cerca],
        ahora: ahora,
        desde: a,
        hasta: h,
        index: index,
        hastaSitio: s,
      );
      expect([for (final v in vs) v.llegada], [t(21, 49), t(21, 49)]);
      expect(vs.first.inicio, t(21, 20), reason: 'same arrival: earlier start');
      expect(vs.first.caminata, 9);
      expect(vs.last.caminata, 6);
      expect(lineas(vs.last), [
        'Sube en Estación A',
        'Bájate en Paradero H',
        'Camina unos 6 min hasta Clínica del Norte',
        'Llegas a Clínica del Norte',
      ]);
    });
  });

  group('the alighting stop has no id', () {
    for (final (nombre, id) in [
      ('no id', null),
      ('an id the phone does not have', 'zonal-NUEVO'),
    ]) {
      test('$nombre: N from the stop sent, after the API\'s own last leg', () {
        final v = vista(bus(bajaId: id, caminaAlFinal: 3), sitio(400));
        expect(lineas(v), [
          'Sube en Estación A',
          'Bájate en Paradero X',
          'Camina unos 3 min hasta Paradero H',
          'Camina unos 2 min hasta Clínica del Norte',
          'Llegas a Clínica del Norte',
        ]);
        expect(v.llegada, t(21, 45), reason: 'API arrival 21:43 plus 2');
        expect(v.caminata, 5);
        expect(v.totalMinutos, 25);
      });
    }

    test('with no API leg after the bus the sitio walk still follows', () {
      final v = vista(bus(bajaId: null), sitio(400));
      expect(lineas(v), [
        'Sube en Estación A',
        'Bájate en Paradero X',
        'Camina unos 2 min hasta Clínica del Norte',
        'Llegas a Clínica del Norte',
      ]);
      expect(v.llegada, t(21, 42));
    });
  });

  group('a walk-only option', () {
    RutaOpcion aPie(int minutos) => RutaOpcion(
      sale: t(21, 0),
      llega: t(21, minutos),
      transbordos: 0,
      caminata: minutos,
      tramos: [
        TramoCaminar(
          minutos: minutos,
          hasta: const ParadaRuta(id: 'zonal-H', nombre: 'Paradero H'),
        ),
      ],
    );

    test('one line: the API minutes plus the sitio walk', () {
      final v = vista(aPie(12), sitio(400));
      expect(lineas(v), [
        'Camina unos 14 min hasta Clínica del Norte',
        'Llegas a Clínica del Norte',
      ]);
      expect(v.inicio, ahora);
      expect(v.llegada, t(21, 14));
      expect(v.caminata, 14);
      expect(v.totalMinutos, 14);
      expect(v.salDesdeTi, isTrue);
    });

    test('a barrio adds nothing to it', () {
      final v = vista(aPie(12), sitio(400, tipo: 'barrio'));
      expect(lineas(v), [
        'Camina unos 12 min hasta Clínica del Norte',
        'Llegas a Clínica del Norte',
      ]);
      expect(v.llegada, t(21, 12));
      expect(v.caminata, 12);
    });
  });

  group('«Hasta» a sitio with no walk', () {
    for (final (nombre, s) in [
      ('a barrio far from the stop', sitio(1500, tipo: 'barrio')),
      ('a localidad', sitio(900, tipo: 'localidad')),
      (
        'a park whose radio covers the metres',
        sitio(500, tipo: 'parque', radio: 550),
      ),
      ('a place 100 m away', sitio(100)),
    ]) {
      test('$nombre: nothing added, «Llegas a» at the API arrival', () {
        final v = vista(bus(), s);
        expect(lineas(v), [
          'Sube en Estación A',
          'Bájate en Paradero X',
          'Llegas a Clínica del Norte',
        ]);
        expect(v.llegada, t(21, 40));
        expect(v.caminata, 0);
        final conApi = vista(bus(caminaAlFinal: 3), s);
        expect(lineas(conApi), [
          'Sube en Estación A',
          'Bájate en Paradero X',
          'Camina unos 3 min hasta Paradero H',
          'Llegas a Clínica del Norte',
        ]);
        expect(conApi.llegada, t(21, 43));
        expect(conApi.caminata, 3);
      });
    }

    test('«Bájate en» stays when the bus ends at the stop that was sent', () {
      final v = vista(
        bus(bajaId: 'zonal-H', bajaNombre: 'Paradero H'),
        sitio(300),
      );
      expect(lineas(v), [
        'Sube en Estación A',
        'Bájate en Paradero H',
        'Llegas a Clínica del Norte',
      ]);
    });

    test('with no sitio the steps are the stop-to-stop ones', () {
      final v = vista(bus(bajaId: 'zonal-H', bajaNombre: 'Paradero H'), null);
      expect(lineas(v), ['Sube en Estación A', 'Llegas a Paradero H']);
      expect(v.llegada, t(21, 40));
    });
  });

  group('a sitio in «Desde»', () {
    late ParaderosCubit paraderos;
    late RutasCubit rutas;
    late ValueNotifier<SitiosIndex?> sitios;
    final pedidos = <(String, String)>[];

    Future<void> abrir(Sitio origen, List<RutaOpcion> opciones) async {
      pedidos.clear();
      sitios = ValueNotifier(SitiosIndex(sitios: [origen]));
      final stops = await parseParaderos(
        utf8.encode(
          jsonEncode({
            'paraderos': [
              for (final p in [a, x, h])
                {
                  'id': p.id,
                  'nombre': p.nombre,
                  'tipo': p.tipo.spoken,
                  'lat': p.punto.latitude,
                  'lon': p.punto.longitude,
                },
            ],
          }),
        ),
      );
      paraderos = ParaderosCubit(
        _Catalog(stops),
        const _SinUbicacion(),
        now: () => ahora,
      );
      await paraderos.start();
      rutas = RutasCubit(
        paraderos: paraderos,
        api: _Api((d, hh) {
          pedidos.add((d, hh));
          return RutasRespuesta(opciones: opciones);
        }),
        sitios: sitios,
        now: () => ahora,
      );
      addTearDown(() async {
        await rutas.close();
        await paraderos.close();
        sitios.dispose();
      });
      await rutas.abrir();
      rutas.escribir('paradero h');
      await rutas.elegir(rutas.state.encontrados.single.paradero);
      rutas.editar(RutasCampo.desde);
      rutas.escribir('origen');
      final fila = rutas.state.encontrados.single;
      await rutas.elegir(fila.paradero, sitio: fila.sitio);
      await pumpEventQueue();
    }

    Sitio origen(double metros, {String tipo = 'hospital', int? radio}) =>
        Sitio(
          id: 'osm-n9',
          nombre: 'Origen Central',
          tipo: tipo,
          punto: GeoPoint(latA + metros / gradoM, lon),
          radio: radio,
        );

    test(
      'the access walk starts at the sitio; early buses drop; «Sal a las»',
      () async {
        await abrir(origen(320), [
          bus(sube: 3, baja: 30, bajaId: 'zonal-H', bajaNombre: 'Paradero H'),
          bus(sube: 4, baja: 31, bajaId: 'zonal-H', bajaNombre: 'Paradero H'),
          bus(sube: 5, baja: 32, bajaId: 'zonal-H', bajaNombre: 'Paradero H'),
          bus(sube: 20, baja: 40, bajaId: 'zonal-H', bajaNombre: 'Paradero H'),
        ]);
        expect(pedidos, [('troncal-A', 'zonal-H')]);
        expect(rutas.state.desdeSitio?.nombre, 'Origen Central');
        expect(rutas.state.desde?.id, 'troncal-A');
        expect(rutas.state.persona, isNull);
        final vs = rutas.alcanzables();
        expect([for (final v in vs) v.opcion.sale], [t(21, 5), t(21, 20)]);
        final v = vs.first;
        expect(lineas(v), [
          'Camina unos 4 min hasta Estación A',
          'Sube en Estación A',
          'Llegas a Paradero H',
        ]);
        expect(v.salDesdeTi, isTrue);
        expect(v.inicio, t(21, 1));
        expect(salidaTexto(v), startsWith('Sal a las '));
        expect(v.caminata, 4);
        expect(v.totalMinutos, 31);
      },
    );

    test(
      'a barrio in «Desde» starts at its stop: no walk, «Sale a las»',
      () async {
        await abrir(origen(320, tipo: 'barrio'), [
          bus(sube: 3, baja: 30, bajaId: 'zonal-H', bajaNombre: 'Paradero H'),
        ]);
        final v = rutas.alcanzables().single;
        expect(lineas(v), ['Sube en Estación A', 'Llegas a Paradero H']);
        expect(v.salDesdeTi, isFalse);
        expect(salidaTexto(v), startsWith('Sale a las '));
        expect(v.caminata, 0);
      },
    );

    test(
      '⇅ carries the sitio to «Hasta», where its walk ends the trip',
      () async {
        await abrir(origen(320), [
          bus(sube: 20, baja: 40, bajaId: 'zonal-H', bajaNombre: 'Paradero H'),
        ]);
        await rutas.intercambiar();
        await pumpEventQueue();
        expect(pedidos.last, ('zonal-H', 'troncal-A'));
        expect(rutas.state.hastaSitio?.nombre, 'Origen Central');
        expect(rutas.state.desdeSitio, isNull);
        expect(rutas.state.hasta?.id, 'troncal-A');
        expect(rutas.state.desde?.id, 'zonal-H');
      },
    );

    test('a sitio 99 m from its stop in «Desde» starts at the stop: no walk, '
        'the bus leaving in 1 min is kept', () async {
      await abrir(origen(99), [
        bus(sube: 1, baja: 30, bajaId: 'zonal-H', bajaNombre: 'Paradero H'),
        bus(sube: 2, baja: 31, bajaId: 'zonal-H', bajaNombre: 'Paradero H'),
      ]);
      expect(index.lugarDeSitio(rutas.state.desdeSitio!)!.minutosAPie, isNull);
      expect(rutas.state.persona, isNull);
      final vs = rutas.alcanzables();
      expect([for (final v in vs) v.opcion.sale], [t(21, 1), t(21, 2)]);
      final v = vs.first;
      expect(lineas(v), ['Sube en Estación A', 'Llegas a Paradero H']);
      expect(v.salDesdeTi, isFalse);
      expect(v.inicio, t(21, 1));
      expect(salidaTexto(v), startsWith('Sale a las '));
      expect(v.caminata, 0);
    });

    test('a park whose stop is inside its radio starts at the stop in '
        '«Desde», as it ends there in «Hasta»', () async {
      await abrir(origen(500, tipo: 'parque', radio: 550), [
        bus(sube: 20, baja: 40, bajaId: 'zonal-H', bajaNombre: 'Paradero H'),
      ]);
      expect(index.lugarDeSitio(rutas.state.desdeSitio!)!.metros, 0);
      final v = rutas.alcanzables().single;
      expect(lineas(v), ['Sube en Estación A', 'Llegas a Paradero H']);
      expect(v.salDesdeTi, isFalse);
      expect(v.inicio, t(21, 20));
      expect(salidaTexto(v), startsWith('Sale a las '));
      expect(v.caminata, 0);
    });
  });
}

class _Api implements RutasApi {
  _Api(this.onPlan);

  final RutasRespuesta Function(String desde, String hasta) onPlan;

  @override
  Future<RutasRespuesta> plan(String desde, String hasta) async =>
      onPlan(desde, hasta);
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
