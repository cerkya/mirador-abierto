import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mirador/src/lugares/sitio.dart';
import 'package:mirador/src/paraderos/device_location.dart';
import 'package:mirador/src/paraderos/paradero.dart';
import 'package:mirador/src/paraderos/paraderos_cubit.dart';
import 'package:mirador/src/rutas/recientes_store.dart';
import 'package:mirador/src/rutas/rutas_api.dart';
import 'package:mirador/src/rutas/rutas_copy.dart';
import 'package:mirador/src/rutas/rutas_cubit.dart';
import 'package:mirador/src/rutas/rutas_models.dart';
import 'package:mirador/src/rutas/rutas_state.dart';
import 'package:mirador/src/rutas/rutas_vista.dart';

import '../paraderos/fakes.dart';
import '../paraderos/salidas_fakes.dart';
import 'rutas_fakes.dart';
import 'rutas_json.dart';

void main() {
  late ParaderosCubit paraderos;
  late RutasCubit rutas;
  late FakeRutasApi api;
  late MemoryRecientesRutasStore recientes;
  late ValueNotifier<SitiosIndex?> sitios;
  late ParaderosIndex index;
  late DateTime reloj;

  Paradero stop(String id) => index.paraderos.firstWhere((p) => p.id == id);

  Future<void> build({
    List<String> guardados = const [],
    SitiosIndex? conSitios = rutasSitios,
    RutasApi? conApi,
    ValueListenable<SitiosEstado>? estado,
    VoidCallback? reintentar,
  }) async {
    index = await rutasIndex();
    reloj = utc(21, 0);
    recientes = MemoryRecientesRutasStore(guardados);
    api = FakeRutasApi();
    sitios = ValueNotifier(conSitios);
    paraderos = ParaderosCubit(
      FakeParaderosCatalog(index: index),
      FakeDeviceLocation(
        position: personaCalle72,
        checked: LocationAccess.granted,
      ),
      salidas: FakeSalidasApi((_) async => const []),
      ultima: MemoryUltimaParadaStore(),
      now: () => reloj,
    );
    rutas = RutasCubit(
      paraderos: paraderos,
      api: conApi ?? api,
      recientes: recientes,
      sitios: sitios,
      sitiosEstado: estado,
      reintentarSitios: reintentar,
      now: () => reloj,
    );
    await paraderos.start();
    await pumpEventQueue();
  }

  tearDown(() async {
    await rutas.close();
    await paraderos.close();
    sitios.dispose();
  });

  group('typing while the places file is missing', () {
    test('asks for it again on each search, and not once it is here', () async {
      final estado = ValueNotifier(SitiosEstado.sinDatos);
      addTearDown(estado.dispose);
      var pedidos = 0;
      await build(conSitios: null, estado: estado, reintentar: () => pedidos++);
      rutas.escribir('la nacho');
      rutas.escribir('la nachos');
      expect(pedidos, 2);
      estado.value = SitiosEstado.cargando;
      rutas.escribir('unal');
      expect(pedidos, 2);
    });
  });

  LugarEncontrado fila(String texto) {
    rutas.escribir(texto);
    return rutas.state.encontrados.firstWhere((l) => l.sitio != null);
  }

  Future<void> elegirSitio(RutasCampo campo, String texto) async {
    rutas.editar(campo);
    final l = fila(texto);
    await rutas.elegir(l.paradero, sitio: l.sitio);
  }

  group('ends hold a sitio', () {
    test('typing lists sitios from the injected places index', () async {
      await build();
      await rutas.abrir();
      final l = fila('santafe');
      expect(l.sitio, santafe);
      expect(l.paradero.id, 'troncal-02000');
    });

    test('with no places index typing lists only stops', () async {
      await build(conSitios: null);
      await rutas.abrir();
      rutas.escribir('santafe');
      expect(rutas.state.encontrados, isEmpty);
    });

    test('«Hasta» keeps the sitio and plans with its nearest stop', () async {
      await build();
      await rutas.abrir();
      await elegirSitio(RutasCampo.hasta, 'santafe');
      expect(rutas.state.hasta?.id, 'troncal-02000');
      expect(rutas.state.hastaSitio, santafe);
      expect(api.calls, [('troncal-07009', 'troncal-02000')]);
      expect(rutas.state.paso, RutasPaso.listo);
    });

    test('a sitio in «Desde» is the walk origin; persona stays null', () async {
      await build();
      await rutas.abrir(hasta: stop('troncal-02000'));
      await elegirSitio(RutasCampo.desde, 'museo');
      expect(rutas.state.desde?.id, 'troncal-07009');
      expect(rutas.state.desdeSitio, museoChico);
      expect(rutas.state.persona, isNull);
      final first = rutas.alcanzables().first;
      expect(first.salDesdeTi, isTrue);
      expect(first.pasos.first.tipo, PasoTipo.camina);
      expect(first.pasos.first.minutos, 6);
      expect(first.pasos.first.lugar, 'Calle 72');
      expect(first.inicio, utc(21, 9).subtract(const Duration(minutes: 6)));
    });

    test('a barrio in «Desde» starts at its stop, with no walk', () async {
      await build();
      final barrio = Sitio(
        id: 'osm-n900',
        nombre: 'El Chicó',
        tipo: 'barrio',
        punto: museoChico.punto,
      );
      await rutas.abrir(hasta: stop('troncal-02000'));
      rutas.editar(RutasCampo.desde);
      await rutas.elegir(stop('troncal-07009'), sitio: barrio);
      expect(rutas.state.desdeSitio, barrio);
      final opciones = rutas.alcanzables();
      expect(opciones, isNotEmpty);
      expect(opciones.first.salDesdeTi, isFalse);
    });

    test('a stop chosen over a sitio end clears the sitio', () async {
      await build();
      await rutas.abrir();
      await elegirSitio(RutasCampo.hasta, 'santafe');
      rutas.editar(RutasCampo.hasta);
      await rutas.elegir(stop('troncal-09100'));
      expect(rutas.state.hastaSitio, isNull);
      await elegirSitio(RutasCampo.desde, 'museo');
      await rutas.usarMiUbicacion();
      expect(rutas.state.desdeSitio, isNull);
      expect(rutas.state.persona, personaCalle72);
    });

    test('⇅ swaps the ends with their sitios', () async {
      await build();
      await rutas.abrir();
      await elegirSitio(RutasCampo.hasta, 'santafe');
      await elegirSitio(RutasCampo.desde, 'museo');
      await rutas.intercambiar();
      expect(rutas.state.desde?.id, 'troncal-02000');
      expect(rutas.state.desdeSitio, santafe);
      expect(rutas.state.hasta?.id, 'troncal-07009');
      expect(rutas.state.hastaSitio, museoChico);
      expect(api.calls.last, ('troncal-02000', 'troncal-07009'));
    });

    test('two sitios on one stop are different states', () async {
      await build();
      const a = RutasState(hastaSitio: santafe);
      const b = RutasState(hastaSitio: mazuren);
      expect(a == b, isFalse);
    });
  });

  group('only stop ids leave the phone', () {
    for (final (nombre, desdeEsSitio, hastaEsSitio) in [
      ('«Hasta» a sitio', false, true),
      ('«Desde» a sitio', true, false),
      ('both sitios', true, true),
    ]) {
      test('$nombre: the whole URL holds only desde and hasta', () async {
        final requests = <http.Request>[];
        await build(
          conApi: HttpRutasApi(
            client: MockClient((request) async {
              requests.add(request);
              return http.Response.bytes(
                utf8.encode(jsonEncode(rutasBody())),
                200,
                headers: {'content-type': 'application/json; charset=utf-8'},
              );
            }),
          ),
        );
        await rutas.abrir();
        if (hastaEsSitio) {
          await elegirSitio(RutasCampo.hasta, 'santafe');
        } else {
          rutas.editar(RutasCampo.hasta);
          await rutas.elegir(stop('troncal-02000'));
        }
        if (desdeEsSitio) await elegirSitio(RutasCampo.desde, 'novios');
        expect(requests, isNotEmpty);
        expect(
          requests.last.url.toString(),
          'https://api-mirador.cerkya.com/v1/rutas'
          '?desde=${desdeEsSitio ? 'troncal-07103' : 'troncal-07009'}'
          '&hasta=troncal-02000',
        );
        for (final r in requests) {
          expect(r.url.queryParameters.keys, ['desde', 'hasta']);
          expect(r.url.path, '/v1/rutas');
          expect(r.method, 'GET');
          expect(r.body, isEmpty);
        }
      });
    }
  });

  group('same stop with a sitio', () {
    test('«Hasta» a sitio at the stop you leave from: no request', () async {
      await build();
      await rutas.abrir();
      await elegirSitio(RutasCampo.hasta, 'teatro');
      expect(rutas.state.paso, RutasPaso.mismoParadero);
      expect(api.calls, isEmpty);
      expect(
        rutasMismoParaderoDe(rutas.state),
        'Teatro Libre queda junto al paradero de donde sales. '
        'Llegas caminando.',
      );
    });

    test('both ends sitios on one stop: no request', () async {
      await build();
      await rutas.abrir();
      await elegirSitio(RutasCampo.desde, 'museo');
      await elegirSitio(RutasCampo.hasta, 'teatro');
      expect(rutas.state.paso, RutasPaso.mismoParadero);
      expect(api.calls, isEmpty);
      expect(
        rutasMismoParaderoDe(rutas.state),
        'Estos dos lugares quedan junto al mismo paradero. Llegas caminando.',
      );
    });

    test('«Desde» a sitio at the stop «Hasta» names: no request', () async {
      await build();
      await rutas.abrir(hasta: stop('troncal-07009'));
      await elegirSitio(RutasCampo.desde, 'museo');
      expect(rutas.state.paso, RutasPaso.mismoParadero);
      expect(api.calls, isEmpty);
      expect(
        rutasMismoParaderoDe(rutas.state),
        'Calle 72 queda junto a Museo del Chicó. Llegas caminando.',
      );
    });

    test('with no sitio the old copy stays', () async {
      await build();
      await rutas.abrir(hasta: stop('troncal-07009'));
      expect(rutasMismoParaderoDe(rutas.state), rutasMismoParadero);
    });
  });

  group('no route, walking wins, out of coverage with a sitio', () {
    Future<RutasState> con(String motivo, {required bool sitio}) async {
      await build();
      api.onPlan = (_, _) async => parseRutas(jsonEncode(sinOpciones(motivo)));
      await rutas.abrir();
      if (sitio) {
        await elegirSitio(RutasCampo.hasta, 'santafe');
      } else {
        rutas.editar(RutasCampo.hasta);
        await rutas.elegir(stop('troncal-02000'));
      }
      return rutas.state;
    }

    test('no route', () async {
      final state = await con('sin_ruta', sitio: true);
      expect(state.paso, RutasPaso.sinRuta);
      expect(
        rutasSinRutaDe(state),
        'No encontramos una ruta en bus para este viaje. Prueba con una '
        'estación o un paradero cercano.',
      );
    });

    test('no route with a sitio only in «Desde»', () async {
      await build();
      api.onPlan = (_, _) async =>
          parseRutas(jsonEncode(sinOpciones('sin_ruta')));
      await rutas.abrir(hasta: stop('troncal-02000'));
      await elegirSitio(RutasCampo.desde, 'museo');
      expect(rutasSinRutaDe(rutas.state), rutasSinRutaLugar);
    });

    test('walking wins', () async {
      final state = await con('a_pie', sitio: true);
      expect(state.paso, RutasPaso.aPie);
      expect(
        rutasAPieDe(state),
        'Centro Comercial Santafé está cerca. Llegas más rápido caminando.',
      );
    });

    test('out of coverage', () async {
      final state = await con('fuera_de_cobertura', sitio: true);
      expect(state.paso, RutasPaso.fueraDeCobertura);
      expect(
        rutasFueraDe(state),
        'Todavía no tenemos rutas cerca de Centro Comercial Santafé. Prueba '
        'con una estación o un paradero cercano.',
      );
    });

    test('without a sitio the old copy stays', () async {
      await build();
      const ninguno = RutasState();
      expect(rutasSinRutaDe(ninguno), rutasSinRuta);
      expect(rutasAPieDe(ninguno), rutasAPie);
      expect(rutasFueraDe(ninguno), rutasFueraParadero);
    });

    test('walking wins and coverage speak of «Hasta» only', () async {
      await build();
      const soloDesde = RutasState(desdeSitio: museoChico);
      expect(rutasAPieDe(soloDesde), rutasAPie);
      expect(rutasFueraDe(soloDesde), rutasFueraParadero);
    });
  });

  group('recents', () {
    test('a sitio is stored by its id and shown by its name', () async {
      await build();
      await rutas.abrir();
      await elegirSitio(RutasCampo.hasta, 'santafe');
      expect(recientes.ids, ['osm-w100']);
      final chip = rutas.state.recientes.single;
      expect(chip.sitio, santafe);
      expect(chip.paradero.id, 'troncal-02000');
    });

    test('a recent sitio plans in one tap to its nearest stop', () async {
      await build(guardados: ['osm-w100']);
      await rutas.prepare();
      final chip = rutas.state.recientes.single;
      await rutas.abrir(hasta: chip.paradero, sitio: chip.sitio);
      expect(rutas.state.hastaSitio, santafe);
      expect(api.calls, [('troncal-07009', 'troncal-02000')]);
      expect(recientes.ids, ['osm-w100']);
    });

    test(
      'an unresolved id is hidden, kept, and shown once places arrive',
      () async {
        await build(guardados: ['osm-w100', 'zonal-001A00'], conSitios: null);
        await rutas.prepare();
        expect(rutas.state.recientes.map((l) => l.paradero.id), [
          'zonal-001A00',
        ]);
        await rutas.abrir();
        rutas.escribir('portal norte');
        await rutas.elegir(rutas.state.encontrados.first.paradero);
        expect(recientes.ids, ['troncal-02000', 'osm-w100', 'zonal-001A00']);
        sitios.value = rutasSitios;
        expect(rutas.state.recientes.map((l) => l.sitio?.id ?? l.paradero.id), [
          'troncal-02000',
          'osm-w100',
          'zonal-001A00',
        ]);
      },
    );

    test('an id that is neither a stop nor a sitio stays hidden', () async {
      await build(guardados: ['osm-gone', 'zonal-001A00']);
      await rutas.prepare();
      expect(rutas.state.recientes.map((l) => l.paradero.id), ['zonal-001A00']);
      expect(recientes.ids, ['osm-gone', 'zonal-001A00']);
    });
  });
}
