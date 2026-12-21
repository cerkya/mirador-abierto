import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mirador/src/hoy/hoy_apis.dart';
import 'package:mirador/src/hoy/hoy_copy.dart';
import 'package:mirador/src/hoy/pico_y_placa.dart';
import 'package:mirador/src/hoy/pico_y_placa_cubit.dart';
import 'package:mirador/src/hoy/pico_y_placa_store.dart';
import 'package:mirador/src/settings/municipio.dart';
import 'package:mirador/src/settings/settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes.dart';
import 'hoy_fixtures.dart';
import 'hoy_harness.dart';
import 'pico_contrato_fixtures.dart';

const tresFranjasCucuta =
    'Hoy NO puedes circular de 7:00 a. m. a 8:30 a. m., '
    'de 11:30 a. m. a 2:30 p. m. y de 5:30 p. m. a 7:30 p. m.';

void main() {
  group('Edge probes: the decree values against the served Cúcuta set', () {
    final reglas = parseReglas(cucutaProduccion);

    test(
      'Wednesday 9 Dec 2026 (the day the city showed 5 y 6): digit 5 is restricted in the three decree windows',
      () {
        expect(
          calcularPicoYPlaca(
            reglas,
            Vehiculo.particular,
            5,
            DateTime(2026, 12, 9),
          ),
          const PicoYPlacaRestringido(
            desde: '07:00',
            hasta: '08:30',
            otrasFranjas: [
              Franja(desde: '11:30', hasta: '14:30'),
              Franja(desde: '17:30', hasta: '19:30'),
            ],
          ),
        );
        expect(
          calcularPicoYPlaca(reglas, Vehiculo.moto, 5, DateTime(2026, 12, 9)),
          const PicoYPlacaRestringido(
            desde: '07:00',
            hasta: '08:30',
            otrasFranjas: [
              Franja(desde: '11:30', hasta: '14:30'),
              Franja(desde: '17:30', hasta: '19:30'),
            ],
          ),
        );
      },
    );

    test(
      'the other days follow the decree table and there is no weekend or festivo',
      () {
        const libre = PicoYPlacaLibre();
        DateTime fecha(int day) => DateTime(2026, 12, day);
        expect(
          calcularPicoYPlaca(reglas, Vehiculo.particular, 3, fecha(9)),
          libre,
        );
        expect(
          calcularPicoYPlaca(reglas, Vehiculo.particular, 5, fecha(7)),
          libre,
        );
        expect(
          calcularPicoYPlaca(reglas, Vehiculo.particular, 1, fecha(8)),
          libre,
        );
        expect(
          calcularPicoYPlaca(reglas, Vehiculo.particular, 9, fecha(11)),
          const PicoYPlacaRestringido(
            desde: '07:00',
            hasta: '08:30',
            otrasFranjas: [
              Franja(desde: '11:30', hasta: '14:30'),
              Franja(desde: '17:30', hasta: '19:30'),
            ],
          ),
        );
        expect(
          calcularPicoYPlaca(reglas, Vehiculo.particular, 1, fecha(12)),
          libre,
        );
        expect(
          calcularPicoYPlaca(reglas, Vehiculo.particular, 0, fecha(13)),
          libre,
        );
        expect(
          calcularPicoYPlaca(reglas, Vehiculo.particular, 5, fecha(20)),
          libre,
        );
      },
    );

    test('the served table covers Monday to Friday only, no taxi rule', () {
      final carro = reglas.para(Vehiculo.particular)!;
      expect(carro.dias, [1, 2, 3, 4, 5]);
      expect(reglas.para(Vehiculo.taxi), isNull);
    });
  });

  group('Edge probes: cubit with the real Cúcuta set', () {
    late FakePicoYPlacaApi api;
    late MemoryPicoYPlacaStore store;
    late DateTime now;

    setUp(() {
      api = FakePicoYPlacaApi();
      store = MemoryPicoYPlacaStore();
      now = DateTime.utc(2026, 12, 9, 13);
      api.onMunicipio = (_) async => (
        reglas: parseReglas(cucutaProduccion),
        texto: jsonText(cucutaProduccion),
      );
    });

    test(
      'a metro-area town (Los Patios) gets the Cúcuta set and the decree answer',
      () async {
        const losPatios = Municipio(
          codigo: '54405',
          nombre: 'Los Patios',
          departamento: 'Norte de Santander',
          consulta: 'Los Patios',
        );
        final cubit = PicoYPlacaCubit(api, store, now: () => now);
        await cubit.ensureLoaded(municipio: losPatios);
        await cubit.chooseVehiculo(Vehiculo.particular);
        await cubit.setDigito('5');
        expect(api.pedidos, ['54405']);
        expect(cubit.state.titulo, 'Pico y placa en Cúcuta');
        expect(cubit.state.respuesta, tresFranjasCucuta);
        await cubit.setDigito('3');
        expect(cubit.state.respuesta, picoFree);
        await cubit.close();
      },
    );
  });

  group('Edge probes: a late 404 for the old town is dropped', () {
    late FakePicoYPlacaApi api;
    late MemoryPicoYPlacaStore store;

    setUp(() {
      api = FakePicoYPlacaApi();
      store = MemoryPicoYPlacaStore();
    });

    test('the old town never answers after the person changed town', () async {
      final cucuta = Completer<ReglasDescargadas>();
      api.onMunicipio = (m) => m == '54001'
          ? cucuta.future
          : Future.value(() {
              final json = ciudadJson(ciudad: 'Tunja', municipio: m);
              return (reglas: parseReglas(json), texto: jsonText(json));
            }());
      final cubit = PicoYPlacaCubit(
        api,
        store,
        now: () => DateTime.utc(2026, 10, 1, 17),
      );
      final bajada = cubit.ensureLoaded(municipio: cucutaMunicipio);
      await cubit.ensureLoaded(municipio: tunjaMunicipio);
      cucuta.completeError(const PicoYPlacaSinDatos());
      await bajada;
      expect(cubit.state.ciudad, 'Tunja');
      expect(cubit.state.resultado, isNot(isA<PicoYPlacaSinReglas>()));
      expect(store.otras.keys, ['15001']);
      await cubit.close();
    });
  });

  group('Edge probes: the store keeps the towns and the digits apart', () {
    test(
      'each town has its own rules key and the first digit is its own value',
      () async {
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        final store = PrefsPicoYPlacaStore(prefs);
        await store.saveReglas('REGLAS-BOGOTA');
        await store.saveReglasDe('54001', 'REGLAS-CUCUTA');
        await store.saveDigito(5);
        await store.savePrimerDigito(7);
        expect(store.reglas, 'REGLAS-BOGOTA');
        expect(store.reglasDe('54001'), 'REGLAS-CUCUTA');
        expect(store.reglasDe('54002'), isNull);
        expect(store.digito, 5);
        expect(store.primerDigito, 7);
        await store.savePrimerDigito(null);
        expect(store.primerDigito, isNull);
        expect(store.digito, 5);
      },
    );
  });

  group('Edge probes: the card on screen', () {
    testWidgets(
      'the town chosen in Ajustes drives the card, and changing the town reloads it',
      (tester) async {
        final api = FakePicoYPlacaApi();
        final harness = HoyHarness(pico: api);
        await harness.pump(
          tester,
          movilidad: {Movilidad.carro},
          saved: {
            'mirador.municipio': [
              '54001',
              'Cúcuta',
              'Norte de Santander',
              'Cúcuta',
            ],
          },
        );
        expect(api.pedidos, ['54001']);
        await reveal(tester, find.text('Pico y placa en Cúcuta'));
        await tapText(tester, 'Carro particular');
        await reveal(tester, find.byKey(const ValueKey('pico-digito-7')));
        await tester.tap(find.byKey(const ValueKey('pico-digito-7')));
        await tester.pumpAndSettle();
        expect(find.text(tresFranjasCucuta), findsOneWidget);
        expect(find.text('Hoy puedes salir'), findsNothing);
        await harness.settings.setMunicipio(Municipio.bogota);
        await tester.pumpAndSettle();
        expect(api.pedidos, ['54001', null]);
        await reveal(tester, find.text(picoTitle));
        expect(find.text('Pico y placa en Cúcuta'), findsNothing);
        expect(find.text(tresFranjasCucuta), findsNothing);
        await reveal(
          tester,
          find.text('Hoy NO puedes circular de 6:00 a. m. a 9:00 p. m.'),
        );
        await reveal(tester, find.byKey(const ValueKey('pico-digito-1')));
        await tester.tap(find.byKey(const ValueKey('pico-digito-1')));
        await tester.pumpAndSettle();
        expect(find.text('Hoy puedes salir'), findsOneWidget);
      },
    );

    testWidgets('a body it cannot read never answers free on screen', (
      tester,
    ) async {
      final api = FakePicoYPlacaApi();
      final mal = ciudadJson(
        reglas: [
          diaFijoJson(
            porDia: {
              '9': [1],
            },
          ),
        ],
      );
      api.onReglas = () async =>
          (reglas: parseReglas(mal), texto: jsonText(mal));
      final harness = HoyHarness(pico: api);
      await harness.pump(tester, movilidad: {Movilidad.carro});
      await tapText(tester, 'Carro particular');
      await reveal(tester, find.byKey(const ValueKey('pico-digito-5')));
      expect(find.text(picoAskDigit), findsOneWidget);
      expect(find.text('Hoy puedes salir'), findsNothing);
      expect(find.text('Hoy no puedes salir'), findsNothing);
      expect(find.text(picoFree), findsNothing);
      await tester.tap(find.byKey(const ValueKey('pico-digito-5')));
      await tester.pumpAndSettle();
      expect(find.text(picoUnknown), findsOneWidget);
      expect(find.text('Hoy puedes salir'), findsNothing);
      expect(find.text(picoFree), findsNothing);
    });

    testWidgets('a rule that has ended says so and hides the digit question', (
      tester,
    ) async {
      final api = FakePicoYPlacaApi();
      final vencida = ciudadJson(
        reglas: [diaFijoJson(vigenteHasta: '2026-07-31')],
      );
      api.onReglas = () async =>
          (reglas: parseReglas(vencida), texto: jsonText(vencida));
      final harness = HoyHarness(pico: api);
      await harness.pump(tester, movilidad: {Movilidad.carro});
      await tapText(tester, 'Carro particular');
      await reveal(
        tester,
        find.text(
          'La regla que tenemos terminó el 31 de julio de 2026. '
          'Todavía no conocemos la nueva.',
        ),
      );
      expect(find.byKey(const ValueKey('pico-digito-5')), findsNothing);
      expect(find.text('Hoy puedes salir'), findsNothing);
      expect(find.text(picoFree), findsNothing);
      expect(find.text('Hoy no puedes salir'), findsNothing);
    });

    testWidgets(
      'a vehicle the set has no rule for says so on screen, never free',
      (tester) async {
        final api = FakePicoYPlacaApi();
        api.onReglas = () async => (
          reglas: parseReglas(cucutaProduccion),
          texto: jsonText(cucutaProduccion),
        );
        final harness = HoyHarness(
          pico: api,
          store: MemoryPicoYPlacaStore(vehiculo: Vehiculo.taxi, digito: 1),
        );
        await harness.pump(
          tester,
          movilidad: {Movilidad.carro},
          saved: {
            'mirador.municipio': [
              '54001',
              'Cúcuta',
              'Norte de Santander',
              'Cúcuta',
            ],
          },
        );
        await reveal(
          tester,
          find.text('Todavía no tenemos el pico y placa de taxis en Cúcuta.'),
        );
        expect(find.text('Hoy puedes salir'), findsNothing);
        expect(find.text(picoFree), findsNothing);
      },
    );
  });
}

const cucutaMunicipio = Municipio(
  codigo: '54001',
  nombre: 'Cúcuta',
  departamento: 'Norte de Santander',
  consulta: 'Cúcuta',
);
const tunjaMunicipio = Municipio(
  codigo: '15001',
  nombre: 'Tunja',
  departamento: 'Boyacá',
  consulta: 'Tunja',
);
