import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mirador/src/hoy/hoy_apis.dart';
import 'package:mirador/src/hoy/hoy_copy.dart';
import 'package:mirador/src/hoy/hoy_http.dart';
import 'package:mirador/src/hoy/pico_y_placa.dart';
import 'package:mirador/src/hoy/pico_y_placa_cubit.dart';
import 'package:mirador/src/settings/municipio.dart';

import 'fakes.dart';
import 'hoy_fixtures.dart';
import 'pico_contrato_fixtures.dart';

void main() {
  late FakePicoYPlacaApi api;
  late MemoryPicoYPlacaStore store;
  late DateTime now;

  setUp(() {
    api = FakePicoYPlacaApi();
    store = MemoryPicoYPlacaStore();
    now = DateTime.utc(2026, 10, 1, 17);
  });

  PicoYPlacaCubit build() => PicoYPlacaCubit(api, store, now: () => now);

  test('starts loading with no answer', () {
    final cubit = build();
    expect(cubit.state.status, PicoYPlacaStatus.loading);
    expect(cubit.state.resultado, isNull);
  });

  test('asks for the vehicle first', () async {
    final cubit = build();
    await cubit.ensureLoaded();
    expect(cubit.state.status, PicoYPlacaStatus.ready);
    expect(cubit.state.respuesta, isNull);
    expect(cubit.state.pendiente, picoChooseVehicle);
    expect(cubit.state.vigenteDesdeTexto, isNull);
    await cubit.close();
  });

  test('asks for the digit once the vehicle is a car or a taxi', () async {
    final cubit = build();
    await cubit.ensureLoaded();
    await cubit.chooseVehiculo(Vehiculo.particular);
    expect(cubit.state.pendiente, picoAskDigit);
    expect(cubit.state.respuesta, isNull);
    await cubit.close();
  });

  test(
    'a car whose plate ends in 6 may not circulate on Thu 1 Oct 2026',
    () async {
      final cubit = build();
      await cubit.ensureLoaded();
      await cubit.chooseVehiculo(Vehiculo.particular);
      await cubit.setDigito('6');
      expect(
        cubit.state.respuesta,
        'Hoy NO puedes circular de 6:00 a. m. a 9:00 p. m.',
      );
      expect(
        cubit.state.vigenteDesdeTexto,
        'Reglas vigentes desde 22 de diciembre de 2025',
      );
      expect(
        cubit.state.fuenteNombre,
        'Decreto Distrital 652 de 2025, artículos 226, 227 y 230',
      );
      expect(cubit.state.fuenteUrl, decretoUrl);
      await cubit.setDigito('1');
      expect(cubit.state.respuesta, 'Hoy puedes circular todo el día.');
      await cubit.close();
    },
  );

  test('a taxi uses the rotation and its own hours', () async {
    final cubit = build();
    await cubit.ensureLoaded();
    await cubit.chooseVehiculo(Vehiculo.taxi);
    await cubit.setDigito('5');
    expect(
      cubit.state.respuesta,
      'Hoy NO puedes circular de 5:30 a. m. a 9:00 p. m.',
    );
    await cubit.setDigito('1');
    expect(cubit.state.respuesta, picoFree);
    await cubit.close();
  });

  test('a moto needs no digit and is exempt', () async {
    final cubit = build();
    await cubit.ensureLoaded();
    await cubit.chooseVehiculo(Vehiculo.moto);
    expect(
      cubit.state.respuesta,
      'Las motos no tienen pico y placa en Bogotá.',
    );
    await cubit.close();
  });

  test('uses today in Bogotá, not in UTC', () async {
    now = DateTime.utc(2026, 10, 2, 3);
    final cubit = build();
    await cubit.ensureLoaded();
    await cubit.chooseVehiculo(Vehiculo.particular);
    await cubit.setDigito('6');
    expect(cubit.state.respuesta, picoRestricted('6:00 a. m.', '9:00 p. m.'));
    await cubit.close();
  });

  test('an invalid digit is not kept', () async {
    final cubit = build();
    await cubit.ensureLoaded();
    await cubit.chooseVehiculo(Vehiculo.particular);
    await cubit.setDigito('6');
    await cubit.setDigito('ab');
    expect(cubit.state.digito, isNull);
    expect(store.digito, isNull);
    await cubit.setDigito('12');
    expect(cubit.state.digito, isNull);
    await cubit.close();
  });

  test('remembers the vehicle and the digit on the phone only', () async {
    final cubit = build();
    await cubit.ensureLoaded();
    await cubit.chooseVehiculo(Vehiculo.taxi);
    await cubit.setDigito('7');
    expect(store.vehiculo, Vehiculo.taxi);
    expect(store.digito, 7);
    await cubit.close();

    final again = build();
    await again.ensureLoaded();
    expect(again.state.vehiculo, Vehiculo.taxi);
    expect(again.state.digito, 7);
    expect(again.state.respuesta, isNotNull);
    await again.close();
  });

  test('keeps the last good rules and works offline', () async {
    final first = build();
    await first.ensureLoaded();
    await first.close();
    expect(store.reglas, isNotNull);

    api.onReglas = () async => throw const HoyOffline();
    store.vehiculo = Vehiculo.particular;
    store.digito = 6;
    final cubit = build();
    await cubit.ensureLoaded();
    expect(cubit.state.respuesta, picoRestricted('6:00 a. m.', '9:00 p. m.'));
    await cubit.close();
  });

  test('shows the saved answer at once while the new rules download', () async {
    store = MemoryPicoYPlacaStore(
      reglas: jsonText(reglasJson()),
      vehiculo: Vehiculo.particular,
      digito: 6,
    );
    final hold = Completer<ReglasDescargadas>();
    api.onReglas = () => hold.future;
    final cubit = build();
    final loading = cubit.ensureLoaded();
    expect(cubit.state.status, PicoYPlacaStatus.ready);
    expect(cubit.state.respuesta, isNotNull);
    hold.completeError(const HoyOffline());
    await loading;
    expect(cubit.state.respuesta, isNotNull);
    await cubit.close();
  });

  test('says it could not check when there are no rules at all', () async {
    api.onReglas = () async => throw const HoyServerError();
    final cubit = build();
    await cubit.ensureLoaded();
    await cubit.chooseVehiculo(Vehiculo.particular);
    await cubit.setDigito('1');
    expect(cubit.state.resultado, const PicoYPlacaNoSePudo());
    expect(cubit.state.respuesta, picoUnknown);
    expect(cubit.state.respuesta, isNot(picoFree));
    await cubit.close();
  });

  test('says it could not check when the saved rules are broken', () async {
    store = MemoryPicoYPlacaStore(reglas: 'no es json');
    api.onReglas = () async => throw const HoyOffline();
    final cubit = build();
    await cubit.ensureLoaded();
    await cubit.chooseVehiculo(Vehiculo.particular);
    await cubit.setDigito('1');
    expect(cubit.state.respuesta, picoUnknown);
    await cubit.close();
  });

  test('says it could not check before the rules are in force', () async {
    now = DateTime.utc(2025, 12, 21, 17);
    final cubit = build();
    await cubit.ensureLoaded();
    await cubit.chooseVehiculo(Vehiculo.particular);
    await cubit.setDigito('1');
    expect(cubit.state.respuesta, picoUnknown);
    await cubit.close();
  });

  test('opening again recomputes for the new day and downloads once', () async {
    final cubit = build();
    await cubit.ensureLoaded();
    await cubit.chooseVehiculo(Vehiculo.particular);
    await cubit.setDigito('6');
    expect(cubit.state.respuesta, picoRestricted('6:00 a. m.', '9:00 p. m.'));
    now = DateTime.utc(2026, 10, 3, 17);
    await cubit.ensureLoaded();
    expect(cubit.state.respuesta, picoFree);
    expect(api.calls, 1);
    await cubit.close();
  });

  test('reads the card aloud with the date and the decree', () async {
    final cubit = build();
    await cubit.ensureLoaded();
    await cubit.chooseVehiculo(Vehiculo.particular);
    await cubit.setDigito('6');
    final spoken = cubit.state.spoken;
    expect(spoken, startsWith('Pico y placa. Hoy NO puedes circular'));
    expect(spoken, contains('Reglas vigentes desde 22 de diciembre de 2025.'));
    expect(spoken, contains('Decreto Distrital 652 de 2025'));
    await cubit.close();
  });

  group('the town chosen in Ajustes', () {
    const cucuta = Municipio(
      codigo: '54001',
      nombre: 'San José de Cúcuta',
      departamento: 'Norte de Santander',
      consulta: 'Cúcuta',
    );
    const tunja = Municipio(
      codigo: '15001',
      nombre: 'Tunja',
      departamento: 'Boyacá',
    );
    const tresFranjas =
        'Hoy NO puedes circular de 7:00 a. m. a 8:30 a. m., '
        'de 11:30 a. m. a 2:30 p. m. y de 5:30 p. m. a 7:30 p. m.';

    test('Bogotá makes no ?municipio= call', () async {
      final cubit = build();
      await cubit.ensureLoaded();
      await cubit.ensureLoaded(municipio: Municipio.bogota);
      expect(api.pedidos, [null]);
      expect(cubit.state.titulo, picoTitle);
      await cubit.close();
    });

    test('another town asks for its code and names the city', () async {
      final cubit = build();
      await cubit.ensureLoaded(municipio: cucuta);
      expect(api.pedidos, ['54001']);
      expect(cubit.state.titulo, 'Pico y placa en Cúcuta');
      await cubit.chooseVehiculo(Vehiculo.particular);
      expect(cubit.state.pendiente, picoAskDigit);
      await cubit.setDigito('7');
      expect(cubit.state.respuesta, tresFranjas);
      expect(
        cubit.state.spoken,
        startsWith('Pico y placa en Cúcuta. $tresFranjas'),
      );
      expect(
        cubit.state.vigenteDesdeTexto,
        'Reglas vigentes desde 1 de julio de 2026 hasta 31 de diciembre de 2026',
      );
      await cubit.setDigito('1');
      expect(cubit.state.respuesta, picoFree);
      expect(store.otras.keys, ['54001']);
      expect(store.reglas, isNull);
      await cubit.close();
    });

    test(
      '404 says we do not have the town yet, never that there is none',
      () async {
        api.onMunicipio = (_) async => throw const PicoYPlacaSinDatos();
        final cubit = build();
        await cubit.ensureLoaded(municipio: tunja);
        expect(cubit.state.resultado, const PicoYPlacaSinReglas());
        expect(
          cubit.state.respuesta,
          'Todavía no tenemos el pico y placa de Tunja.',
        );
        await cubit.chooseVehiculo(Vehiculo.particular);
        await cubit.setDigito('1');
        expect(
          cubit.state.respuesta,
          'Todavía no tenemos el pico y placa de Tunja.',
        );
        expect(cubit.state.pide, isNull);
        expect(cubit.state.spoken, contains('Todavía no tenemos'));
        expect(cubit.state.spoken, isNot(contains('no hay')));
        expect(store.otras, isEmpty);
        await cubit.close();
      },
    );

    test('offline in another town never uses the Bogotá rules', () async {
      store = MemoryPicoYPlacaStore(
        reglas: jsonText(reglasJson()),
        vehiculo: Vehiculo.particular,
        digito: 6,
      );
      api.onMunicipio = (_) async => throw const HoyOffline();
      final cubit = build();
      await cubit.ensureLoaded(municipio: cucuta);
      expect(cubit.state.respuesta, picoUnknown);
      await cubit.close();
    });

    test('offline in another town uses that town\'s saved rules', () async {
      store = MemoryPicoYPlacaStore(
        vehiculo: Vehiculo.particular,
        digito: 7,
        otras: {'54001': jsonText(ciudadJson())},
      );
      api.onMunicipio = (_) async => throw const HoyServerError();
      final cubit = build();
      await cubit.ensureLoaded(municipio: cucuta);
      expect(cubit.state.respuesta, tresFranjas);
      await cubit.close();
    });

    test('changing the town reloads, and back to Bogotá too', () async {
      store = MemoryPicoYPlacaStore(vehiculo: Vehiculo.particular, digito: 7);
      final cubit = build();
      final bogota = picoRestricted('6:00 a. m.', '9:00 p. m.');
      await cubit.ensureLoaded();
      expect(cubit.state.respuesta, bogota);
      await cubit.ensureLoaded(municipio: cucuta);
      expect(cubit.state.respuesta, tresFranjas);
      await cubit.ensureLoaded(municipio: Municipio.bogota);
      expect(cubit.state.respuesta, bogota);
      expect(cubit.state.titulo, picoTitle);
      expect(api.pedidos, [null, '54001', null]);
      await cubit.close();
    });

    test('a late answer for the old town is not shown nor saved', () async {
      store = MemoryPicoYPlacaStore(vehiculo: Vehiculo.particular, digito: 7);
      final hold = Completer<ReglasDescargadas>();
      api.onReglas = () => hold.future;
      final cubit = build();
      final bogota = cubit.ensureLoaded();
      await cubit.ensureLoaded(municipio: cucuta);
      expect(cubit.state.respuesta, tresFranjas);
      final json = reglasJson();
      hold.complete((reglas: parseReglas(json), texto: jsonText(json)));
      await bogota;
      expect(cubit.state.respuesta, tresFranjas);
      expect(cubit.state.titulo, 'Pico y placa en Cúcuta');
      expect(store.reglas, isNull);
      await cubit.close();
    });

    test('after vigenteHasta it says the rule ended, never free', () async {
      now = DateTime.utc(2027, 1, 1, 17);
      final cubit = build();
      await cubit.ensureLoaded(municipio: cucuta);
      await cubit.chooseVehiculo(Vehiculo.particular);
      const terminada =
          'La regla que tenemos terminó el 31 de diciembre de 2026. '
          'Todavía no conocemos la nueva.';
      expect(cubit.state.respuesta, terminada);
      expect(cubit.state.pendiente, isNull);
      expect(cubit.state.pide, isNull);
      await cubit.setDigito('1');
      expect(cubit.state.respuesta, terminada);
      expect(cubit.state.resultado, isA<PicoYPlacaVencida>());
      await cubit.close();
    });

    test('a first-digit rule asks for the first number, kept apart', () async {
      store = MemoryPicoYPlacaStore(vehiculo: Vehiculo.moto, digito: 7);
      api.onMunicipio = (m) async {
        final json = ciudadJson(
          ciudad: 'Medellín',
          municipio: m,
          reglas: [diaFijoJson(vehiculo: 'moto', digito: 'primero')],
        );
        return (reglas: parseReglas(json), texto: jsonText(json));
      };
      final cubit = build();
      await cubit.ensureLoaded(
        municipio: const Municipio(
          codigo: '05001',
          nombre: 'Medellín',
          departamento: 'Antioquia',
        ),
      );
      expect(cubit.state.pide, DigitoPlaca.primero);
      expect(cubit.state.pendiente, 'Escribe el primer número de la placa.');
      expect(cubit.state.respuesta, isNull);
      await cubit.setPrimerDigito('7');
      expect(cubit.state.respuesta, tresFranjas);
      expect(store.primerDigito, 7);
      await cubit.setPrimerDigito('1');
      expect(cubit.state.respuesta, picoFree);
      expect(store.primerDigito, 1);
      expect(store.digito, 7);
      await cubit.setPrimerDigito('x');
      expect(store.primerDigito, isNull);
      expect(cubit.state.respuesta, isNull);
      await cubit.close();
    });

    test('a vehicle the town has no rule for says so, never free', () async {
      store = MemoryPicoYPlacaStore(vehiculo: Vehiculo.taxi, digito: 1);
      api.onMunicipio = (_) async => (
        reglas: parseReglas(cucutaProduccion),
        texto: jsonText(cucutaProduccion),
      );
      final cubit = build();
      await cubit.ensureLoaded(municipio: cucuta);
      expect(
        cubit.state.resultado,
        const PicoYPlacaSinReglas(deVehiculo: true),
      );
      expect(
        cubit.state.respuesta,
        'Todavía no tenemos el pico y placa de taxis en Cúcuta.',
      );
      expect(cubit.state.pide, isNull);
      expect(cubit.state.pendiente, isNull);
      await cubit.chooseVehiculo(Vehiculo.particular);
      expect(cubit.state.respuesta, picoFree);
      await cubit.close();
    });

    test('Bogotá with a missing rule keeps today\'s answer', () async {
      api.onReglas = () async {
        final json = reglasJson(reglas: [particularJson()]);
        return (reglas: parseReglas(json), texto: jsonText(json));
      };
      store = MemoryPicoYPlacaStore(vehiculo: Vehiculo.taxi, digito: 1);
      final cubit = build();
      await cubit.ensureLoaded();
      expect(cubit.state.respuesta, picoUnknown);
      await cubit.close();
    });

    test('an exempt vehicle elsewhere names that city', () async {
      api.onMunicipio = (m) async {
        final json = ciudadJson(
          municipio: m,
          reglas: [
            {
              'vehiculo': 'moto',
              'vigenteDesde': '2026-07-01',
              'esquema': {'tipo': 'exento'},
            },
            {
              'vehiculo': 'taxi',
              'vigenteDesde': '2026-07-01',
              'esquema': {'tipo': 'exento'},
            },
          ],
        );
        return (reglas: parseReglas(json), texto: jsonText(json));
      };
      final cubit = build();
      await cubit.ensureLoaded(municipio: cucuta);
      await cubit.chooseVehiculo(Vehiculo.moto);
      expect(
        cubit.state.respuesta,
        'Las motos no tienen pico y placa en Cúcuta.',
      );
      await cubit.chooseVehiculo(Vehiculo.taxi);
      expect(
        cubit.state.respuesta,
        'Los taxis no tienen pico y placa en Cúcuta.',
      );
      await cubit.close();
    });
  });
}
