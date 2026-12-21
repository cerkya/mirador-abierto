import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:mirador/src/paraderos/device_location.dart';
import 'package:mirador/src/paraderos/paradero.dart';
import 'package:mirador/src/paraderos/paraderos_catalog.dart';
import 'package:mirador/src/paraderos/paraderos_cubit.dart';
import 'package:mirador/src/paraderos/paraderos_state.dart';
import 'package:mirador/src/rutas/recientes_store.dart';
import 'package:mirador/src/rutas/rutas_api.dart';
import 'package:mirador/src/rutas/rutas_cubit.dart';
import 'package:mirador/src/rutas/rutas_models.dart';
import 'package:mirador/src/rutas/rutas_state.dart';

import '../paraderos/fakes.dart';
import '../paraderos/salidas_fakes.dart';
import 'rutas_fakes.dart';
import 'rutas_json.dart';

void main() {
  late ParaderosCubit paraderos;
  late RutasCubit rutas;
  late FakeRutasApi api;
  late FakeSalidasApi salidas;
  late MemoryUltimaParadaStore ultima;
  late MemoryRecientesRutasStore recientes;
  late ParaderosIndex index;
  late DateTime reloj;

  Paradero stop(String id) => index.paraderos.firstWhere((p) => p.id == id);

  Future<void> build({bool start = true}) async {
    index = await rutasIndex();
    reloj = utc(21, 0);
    salidas = FakeSalidasApi((_) async => const []);
    ultima = MemoryUltimaParadaStore();
    recientes = MemoryRecientesRutasStore();
    api = FakeRutasApi();
    paraderos = ParaderosCubit(
      FakeParaderosCatalog(index: index),
      FakeDeviceLocation(
        position: personaCalle72,
        checked: LocationAccess.granted,
      ),
      salidas: salidas,
      ultima: ultima,
      now: () => reloj,
    );
    rutas = RutasCubit(
      paraderos: paraderos,
      api: api,
      recientes: recientes,
      now: () => reloj,
    );
    if (start) {
      await paraderos.start();
      await pumpEventQueue();
    }
  }

  tearDown(() async {
    await rutas.close();
    await paraderos.close();
  });

  group('origin', () {
    test(
      '«Desde» defaults to the stop Moverme saved, with the person',
      () async {
        await build();
        await rutas.abrir();
        expect(rutas.state.desde?.id, 'troncal-07009');
        expect(rutas.state.persona, personaCalle72);
        expect(rutas.state.editando, RutasCampo.hasta);
      },
    );

    test('editing «Desde» or swapping never touches Moverme', () async {
      await build();
      final asked = [...salidas.asked];
      final saved = [...ultima.guardados];
      final moverme = paraderos.state;
      await rutas.abrir();
      rutas.escribir('portal norte');
      await rutas.elegir(rutas.state.encontrados.first.paradero);
      rutas.editar(RutasCampo.desde);
      rutas.escribir('iserra');
      await rutas.elegir(rutas.state.encontrados.first.paradero);
      await rutas.intercambiar();
      await pumpEventQueue();
      expect(api.calls, [
        ('troncal-07009', 'troncal-02000'),
        ('zonal-001A00', 'troncal-02000'),
        ('troncal-02000', 'zonal-001A00'),
      ]);
      expect(salidas.asked, asked);
      expect(ultima.guardados, saved);
      expect(ultima.codigo, 'troncal-07009');
      expect(identical(paraderos.state, moverme), isTrue);
    });

    test('it follows Moverme and plans again until edited', () async {
      await build();
      await rutas.abrir(hasta: stop('troncal-02000'));
      await paraderos.pickStation(stop('troncal-07103'));
      await pumpEventQueue();
      expect(rutas.state.desde?.id, 'troncal-07103');
      expect(rutas.state.persona, isNull);
      expect(api.calls.last, ('troncal-07103', 'troncal-02000'));
      await rutas.intercambiar();
      final calls = api.calls.length;
      await paraderos.pickStation(stop('troncal-09100'));
      await pumpEventQueue();
      expect(rutas.state.desde?.id, 'troncal-02000');
      expect(api.calls, hasLength(calls));
    });

    test('with no saved stop «Desde» is empty and asked for', () async {
      await build(start: false);
      await rutas.abrir(hasta: stop('troncal-02000'));
      expect(rutas.state.desde, isNull);
      expect(rutas.state.editando, RutasCampo.desde);
      expect(api.calls, isEmpty);
    });

    test('«Usar mi ubicación» goes through Moverme and plans', () async {
      await build(start: false);
      await rutas.abrir(hasta: stop('troncal-02000'));
      await rutas.usarMiUbicacion();
      expect(rutas.state.desde?.id, 'troncal-07009');
      expect(api.calls, [('troncal-07009', 'troncal-02000')]);
    });
  });

  group('plan', () {
    test('a recent chip plans in one tap', () async {
      await build();
      await rutas.abrir(hasta: stop('troncal-02000'));
      expect(api.calls, [('troncal-07009', 'troncal-02000')]);
      expect(rutas.state.paso, RutasPaso.listo);
    });

    test('equal ends never call', () async {
      await build();
      await rutas.abrir(hasta: stop('troncal-07009'));
      expect(rutas.state.paso, RutasPaso.mismoParadero);
      expect(api.calls, isEmpty);
    });

    test('twins across the road are equal ends', () async {
      await build();
      await rutas.abrir();
      rutas.editar(RutasCampo.desde);
      await rutas.elegir(stop('zonal-001B00'));
      rutas.editar(RutasCampo.hasta);
      rutas.escribir('iserra');
      await rutas.elegir(rutas.state.encontrados.single.paradero);
      expect(rutas.state.paso, RutasPaso.mismoParadero);
      expect(api.calls, isEmpty);
    });

    test('typing sends nothing', () async {
      await build();
      await rutas.abrir();
      for (final t in ['p', 'po', 'por', 'port']) {
        rutas.escribir(t);
      }
      expect(rutas.state.encontrados, isNotEmpty);
      expect(api.calls, isEmpty);
    });
  });

  group('states', () {
    for (final (name, answer, paso) in [
      ('sin_ruta', sinOpciones('sin_ruta'), RutasPaso.sinRuta),
      ('sin_servicio', sinOpciones('sin_servicio'), RutasPaso.sinServicio),
      ('a_pie', sinOpciones('a_pie'), RutasPaso.aPie),
      (
        'fuera_de_cobertura',
        sinOpciones('fuera_de_cobertura'),
        RutasPaso.fueraDeCobertura,
      ),
    ]) {
      test('motivo $name', () async {
        await build();
        api.onPlan = (_, _) async => parseRutas(jsonEncode(answer));
        await rutas.abrir(hasta: stop('troncal-02000'));
        expect(rutas.state.paso, paso);
      });
    }

    for (final (name, error, paso) in [
      ('offline', const RutasOffline(), RutasPaso.offline),
      ('404', const RutasParaderoNoEncontrado(), RutasPaso.fueraDeCobertura),
      ('error', const RutasFallo(), RutasPaso.error),
    ]) {
      test('$name maps to its state and Reintentar asks again', () async {
        await build();
        api.onPlan = (_, _) async => throw error;
        await rutas.abrir(hasta: stop('troncal-02000'));
        expect(rutas.state.paso, paso);
        api.onPlan = (_, _) async => parseRutas(jsonEncode(rutasBody()));
        await rutas.reintentar();
        expect(rutas.state.paso, RutasPaso.listo);
        expect(api.calls, hasLength(2));
      });
    }
  });

  group('clock', () {
    test(
      'when no option is left it asks again, at most once a minute',
      () async {
        await build();
        await rutas.abrir(hasta: stop('troncal-02000'));
        expect(rutas.alcanzables(), hasLength(2));
        reloj = utc(21, 20);
        expect(rutas.alcanzables(), isEmpty);
        await rutas.revisarReloj();
        expect(api.calls, hasLength(2));
        reloj = utc(21, 20, 30);
        await rutas.revisarReloj();
        expect(api.calls, hasLength(2));
      },
    );

    test('after 5 minutes away it asks again on return', () async {
      await build();
      await rutas.abrir(hasta: stop('troncal-02000'));
      reloj = utc(21, 3);
      await rutas.revisarReloj(alVolver: true);
      expect(api.calls, hasLength(1));
      reloj = utc(21, 5);
      await rutas.revisarReloj(alVolver: true);
      expect(api.calls, hasLength(2));
    });
  });

  group('recents', () {
    test(
      'a chosen destination is kept first; Borrar recientes empties',
      () async {
        await build();
        await rutas.abrir();
        rutas.escribir('iserra');
        await rutas.elegir(rutas.state.encontrados.single.paradero);
        expect(recientes.ids, ['zonal-001A00']);
        expect(rutas.state.recientes.map((l) => l.paradero.id), [
          'zonal-001A00',
        ]);
        await rutas.borrarRecientes();
        expect(recientes.ids, isEmpty);
        expect(rutas.state.recientes, isEmpty);
      },
    );
  });

  test('the planner is hidden without the stops file', () async {
    await build(start: false);
    final sinArchivo = ParaderosCubit(
      FakeParaderosCatalog(),
      FakeDeviceLocation(),
    );
    final oculto = RutasCubit(paraderos: sinArchivo, api: api);
    await oculto.prepare();
    expect(oculto.state.disponible, isFalse);
    await rutas.prepare();
    expect(rutas.state.disponible, isTrue);
    await oculto.close();
    await sinArchivo.close();
  });

  test('the planner shows once a late download lands', () async {
    await build(start: false);
    final catalog = FakeParaderosCatalog(
      onRefresh: () async => const ParaderosUnreachable(),
    );
    final tarde = ParaderosCubit(catalog, FakeDeviceLocation());
    final planner = RutasCubit(paraderos: tarde, api: api);
    await planner.prepare();
    expect(planner.state.disponible, isFalse);
    catalog.onRefresh = () async => ParaderosUpdated(index);
    await tarde.retry();
    await pumpEventQueue();
    expect(planner.state.disponible, isTrue);
    await planner.close();
    await tarde.close();
  });

  test('Moverme statuses stay as before', () async {
    await build();
    expect(paraderos.state.status, ParaderosStatus.results);
  });
}
