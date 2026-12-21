import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mirador/src/hoy/hoy_apis.dart';
import 'package:mirador/src/hoy/hoy_copy.dart';
import 'package:mirador/src/hoy/hoy_http.dart';
import 'package:mirador/src/hoy/pico_y_placa.dart';
import 'package:mirador/src/paraderos/device_location.dart';
import 'package:mirador/src/paraderos/geo.dart';
import 'package:mirador/src/paraderos/salidas_models.dart';
import 'package:mirador/src/quejas/dias_habiles.dart';
import 'package:mirador/src/quejas/mis_quejas.dart';
import 'package:mirador/src/quejas/queja_tema.dart';
import 'package:mirador/src/settings/municipio.dart';
import 'package:mirador/src/settings/settings.dart';

import '../mercado/fake_mercado_api.dart';
import '../paraderos/fakes.dart';
import '../paraderos/salidas_fakes.dart';
import 'fakes.dart';
import 'hoy_fixtures.dart';
import 'hoy_harness.dart';
import 'pico_contrato_fixtures.dart';

void main() {
  late HoyHarness h;

  setUp(() {
    h = HoyHarness();
  });

  Future<void> conParadero(WidgetTester tester) async {
    h.salidas = FakeSalidasApi((_) async => [rutaEn('B12', 'Portal Norte', 9)]);
    await h.pump(tester);
    await ubicarParadero(tester);
    await tester.pumpAndSettle();
  }

  group('bus', () {
    testWidgets('shows the next bus big', (tester) async {
      await conParadero(tester);
      final bloque = find.byKey(const ValueKey('hoy-bus'));
      expect(bloque, findsOneWidget);
      expect(
        find.descendant(of: bloque, matching: find.text('Tu próximo bus')),
        findsOneWidget,
      );
      expect(find.descendant(of: bloque, matching: find.text('9')), findsOne);
      expect(find.descendant(of: bloque, matching: find.text('min')), findsOne);
      expect(find.descendant(of: bloque, matching: find.text('B12')), findsOne);
      expect(
        find.descendant(
          of: bloque,
          matching: find.textContaining('hacia Portal Norte · desde '),
        ),
        findsOneWidget,
      );
      expect(find.text(salidasHorarioNote), findsOneWidget);
      expect(find.text('Horario'), findsOneWidget);
      expect(find.byKey(const ValueKey('hoy-pico')), findsNothing);
    });

    testWidgets('with no stop and no permission it offers the location', (
      tester,
    ) async {
      await h.pump(tester);
      expect(find.text('Tu próximo bus'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('hoy-bus')),
          matching: find.widgetWithText(CkButton, 'Usar mi ubicación'),
        ),
        findsOneWidget,
      );
      expect(find.text('min'), findsNothing);
    });

    testWidgets('the bus block implies no live tracking', (tester) async {
      h.salidas = FakeSalidasApi(
        (_) async => [rutaEn('B12', 'Portal Norte', 9)],
      );
      await h.pump(tester);
      await ubicarParadero(tester);
      await tester.pumpAndSettle();
      expect(find.text('B12'), findsWidgets);
      expect(find.byKey(const ValueKey('hoy-bus-icono')), findsNothing);
      expect(find.byKey(const ValueKey('hoy-bus-riel')), findsNothing);
      expect(find.text('Son horarios, no tiempos en vivo.'), findsWidgets);
    });
  });

  group('pico y placa', () {
    Future<void> carro(WidgetTester tester) =>
        h.pump(tester, movilidad: {Movilidad.carro});

    testWidgets('a restricted digit says you cannot go out', (tester) async {
      h.store = MemoryPicoYPlacaStore(vehiculo: Vehiculo.particular, digito: 6);
      await carro(tester);
      final bloque = find.byKey(const ValueKey('hoy-pico'));
      expect(bloque, findsOneWidget);
      expect(find.text('Hoy no puedes salir'), findsOneWidget);
      expect(
        find.text('Hoy NO puedes circular de 6:00 a. m. a 9:00 p. m.'),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('hoy-bus')), findsNothing);
    });

    testWidgets('the band shows the restriction and now', (tester) async {
      h.store = MemoryPicoYPlacaStore(vehiculo: Vehiculo.particular, digito: 6);
      await carro(tester);
      final banda = find.byKey(const ValueKey('pico-banda'));
      expect(banda, findsOneWidget);
      final semantics = tester.getSemantics(banda);
      expect(
        semantics.label,
        'Restricción de 6:00 a. m. a 9:00 p. m.; ahora son las 12:00 p. m.',
      );
      expect(find.text('ahora'), findsOneWidget);
      for (final hora in ['0:00', '12:00', '24:00']) {
        expect(find.text(hora), findsOneWidget);
      }
    });

    testWidgets('the ten plate digits are chips and pick the verdict', (
      tester,
    ) async {
      h.store = MemoryPicoYPlacaStore(vehiculo: Vehiculo.particular, digito: 6);
      await carro(tester);
      for (var n = 0; n <= 9; n++) {
        final chip = find.byKey(ValueKey('pico-digito-$n'));
        expect(chip, findsOneWidget, reason: 'digit $n');
        final size = tester.getSize(chip);
        expect(size.width, greaterThanOrEqualTo(44));
        expect(size.height, greaterThanOrEqualTo(44));
      }
      await tester.tap(find.byKey(const ValueKey('pico-digito-1')));
      await tester.pumpAndSettle();
      expect(find.text('Hoy puedes salir'), findsOneWidget);
      expect(find.text(picoFree), findsOneWidget);
      expect(h.store!.digito, 1);
      await tester.tap(find.byKey(const ValueKey('pico-digito-0')));
      await tester.pumpAndSettle();
      expect(find.text('Hoy no puedes salir'), findsOneWidget);
      expect(h.store!.digito, 0);
    });

    testWidgets('a car with no digit asks for it and says nothing else', (
      tester,
    ) async {
      await carro(tester);
      expect(find.text(picoAskDigit), findsOneWidget);
      expect(find.text('Hoy puedes salir'), findsNothing);
      expect(find.text('Hoy no puedes salir'), findsNothing);
      expect(h.store!.vehiculo, Vehiculo.particular);
    });

    testWidgets('with no rules it never says you can go out', (tester) async {
      h.pico = FakePicoYPlacaApi(
        onReglas: () async => throw const HoyOffline(),
      );
      h.store = MemoryPicoYPlacaStore(vehiculo: Vehiculo.particular, digito: 1);
      await carro(tester);
      expect(find.text(picoUnknown), findsOneWidget);
      expect(find.text('Hoy puedes salir'), findsNothing);
      expect(find.text('Hoy no puedes salir'), findsNothing);
    });

    testWidgets('taxi stays reachable inside the block', (tester) async {
      h.store = MemoryPicoYPlacaStore(vehiculo: Vehiculo.particular, digito: 5);
      await carro(tester);
      await tester.tap(find.text('Taxi'));
      await tester.pumpAndSettle();
      expect(h.store!.vehiculo, Vehiculo.taxi);
      expect(find.text('Hoy no puedes salir'), findsOneWidget);
      expect(
        find.text('Hoy NO puedes circular de 5:30 a. m. a 9:00 p. m.'),
        findsOneWidget,
      );
      expect(find.text('Moto'), findsNothing);
    });

    testWidgets('a moto has no digits and may go out', (tester) async {
      await h.pump(tester, movilidad: {Movilidad.moto});
      expect(find.text('Hoy puedes salir'), findsOneWidget);
      expect(find.text(picoExempt), findsOneWidget);
      expect(find.byKey(const ValueKey('pico-digito-1')), findsNothing);
      expect(find.text('Taxi'), findsNothing);
      expect(h.store!.vehiculo, Vehiculo.moto);
    });

    testWidgets('the saved choice and the decree link are kept', (
      tester,
    ) async {
      h.store = MemoryPicoYPlacaStore(vehiculo: Vehiculo.particular, digito: 6);
      await carro(tester);
      expect(
        find.text('Reglas vigentes desde 22 de diciembre de 2025'),
        findsOneWidget,
      );
      expect(
        find.text('Decreto Distrital 652 de 2025, artículos 226, 227 y 230'),
        findsOneWidget,
      );
      await tapText(tester, 'Ver el decreto');
      expect(h.abiertas, [Uri.parse(decretoUrl)]);
    });
  });

  group('pico y placa in another town', () {
    const cucuta = {
      'mirador.municipio': [
        '54001',
        'San José de Cúcuta',
        'Norte de Santander',
        'Cúcuta',
      ],
    };
    const tresFranjas =
        'Hoy NO puedes circular de 7:00 a. m. a 8:30 a. m., '
        'de 11:30 a. m. a 2:30 p. m. y de 5:30 p. m. a 7:30 p. m.';

    Future<void> carroEn(
      WidgetTester tester, [
      Map<String, Object> saved = cucuta,
    ]) => h.pump(tester, movilidad: {Movilidad.carro}, saved: saved);

    testWidgets('names the city, lists every window and asks only that town', (
      tester,
    ) async {
      h.pico = FakePicoYPlacaApi();
      h.store = MemoryPicoYPlacaStore(vehiculo: Vehiculo.particular, digito: 7);
      await carroEn(tester);
      expect(find.text('Pico y placa en Cúcuta'), findsOneWidget);
      expect(find.text('Hoy tienes pico y placa'), findsOneWidget);
      expect(find.text(tresFranjas), findsOneWidget);
      expect(
        tester.getSemantics(find.byKey(const ValueKey('pico-banda'))).label,
        'Restricción de 7:00 a. m. a 8:30 a. m., de 11:30 a. m. a 2:30 p. m. '
        'y de 5:30 p. m. a 7:30 p. m.; ahora son las 12:00 p. m.',
      );
      expect(
        find.byWidgetPredicate(
          (w) =>
              w.key is ValueKey<String> &&
              (w.key! as ValueKey<String>).value.startsWith('pico-franja-'),
        ),
        findsNWidgets(3),
      );
      expect(h.pico!.pedidos, ['54001']);
    });

    testWidgets('404 says we do not have the town yet', (tester) async {
      h.pico = FakePicoYPlacaApi(
        onMunicipio: (_) async => throw const PicoYPlacaSinDatos(),
      );
      h.store = MemoryPicoYPlacaStore(vehiculo: Vehiculo.particular, digito: 1);
      await carroEn(tester);
      expect(
        find.text('Todavía no tenemos el pico y placa de Cúcuta.'),
        findsOneWidget,
      );
      expect(find.text('Hoy puedes salir'), findsNothing);
      expect(find.text('Hoy no puedes salir'), findsNothing);
      expect(find.byKey(const ValueKey('pico-digito-1')), findsNothing);
    });

    testWidgets('a rule that has ended is neither free nor restricted', (
      tester,
    ) async {
      h.pico = FakePicoYPlacaApi(
        onMunicipio: (m) async {
          final json = ciudadJson(
            municipio: m,
            reglas: [diaFijoJson(vigenteHasta: '2026-09-30')],
          );
          return (reglas: parseReglas(json), texto: jsonText(json));
        },
      );
      h.store = MemoryPicoYPlacaStore(vehiculo: Vehiculo.particular, digito: 1);
      await carroEn(tester);
      expect(
        find.text(
          'La regla que tenemos terminó el 30 de septiembre de 2026. '
          'Todavía no conocemos la nueva.',
        ),
        findsOneWidget,
      );
      expect(find.text('Hoy puedes salir'), findsNothing);
      expect(find.text('Hoy no puedes salir'), findsNothing);
    });

    testWidgets('a moto by first digit asks for the first number', (
      tester,
    ) async {
      h.pico = FakePicoYPlacaApi(
        onMunicipio: (m) async {
          final json = ciudadJson(
            ciudad: 'Medellín',
            municipio: m,
            reglas: [diaFijoJson(vehiculo: 'moto', digito: 'primero')],
          );
          return (reglas: parseReglas(json), texto: jsonText(json));
        },
      );
      h.store = MemoryPicoYPlacaStore(digito: 7);
      await h.pump(
        tester,
        movilidad: {Movilidad.moto},
        saved: {
          'mirador.municipio': ['05001', 'Medellín', 'Antioquia', 'Medellín'],
        },
      );
      expect(find.text('Pico y placa en Medellín'), findsOneWidget);
      expect(find.text('Primer número de la placa'), findsOneWidget);
      expect(find.text(picoDigitLabel), findsNothing);
      expect(find.text('Escribe el primer número de la placa.'), findsOne);
      await tester.tap(find.byKey(const ValueKey('pico-primer-digito-7')));
      await tester.pumpAndSettle();
      expect(find.text('Hoy tienes pico y placa'), findsOneWidget);
      expect(h.store!.primerDigito, 7);
      expect(h.store!.digito, 7);
      await tester.tap(find.byKey(const ValueKey('pico-primer-digito-1')));
      await tester.pumpAndSettle();
      expect(find.text('Hoy puedes salir'), findsOneWidget);
      expect(h.store!.digito, 7);
    });

    testWidgets('changing the town in Ajustes reloads the card', (
      tester,
    ) async {
      h.pico = FakePicoYPlacaApi();
      h.store = MemoryPicoYPlacaStore(vehiculo: Vehiculo.particular, digito: 7);
      await h.pump(tester, movilidad: {Movilidad.carro});
      expect(find.text(picoTitle), findsOneWidget);
      await h.settings.setMunicipio(
        const Municipio(
          codigo: '54001',
          nombre: 'San José de Cúcuta',
          departamento: 'Norte de Santander',
          consulta: 'Cúcuta',
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Pico y placa en Cúcuta'), findsOneWidget);
      expect(find.text(tresFranjas), findsOneWidget);
      expect(find.text('Hoy tienes pico y placa'), findsOneWidget);
      expect(find.text('Hoy no puedes salir'), findsNothing);
      expect(h.pico!.pedidos, [null, '54001']);
    });

    testWidgets('a taxi in Cúcuta says we do not have its rule', (
      tester,
    ) async {
      h.pico = FakePicoYPlacaApi(
        onMunicipio: (_) async => (
          reglas: parseReglas(cucutaProduccion),
          texto: jsonText(cucutaProduccion),
        ),
      );
      h.store = MemoryPicoYPlacaStore(vehiculo: Vehiculo.taxi, digito: 1);
      await carroEn(tester);
      expect(
        find.text('Todavía no tenemos el pico y placa de taxis en Cúcuta.'),
        findsOneWidget,
      );
      expect(find.text('Hoy puedes salir'), findsNothing);
      expect(find.byKey(const ValueKey('pico-digito-1')), findsNothing);
    });

    testWidgets('three windows fit a 360 dp phone at Máxima', (tester) async {
      await loadFonts(tester);
      h.pico = FakePicoYPlacaApi(
        onMunicipio: (_) async => (
          reglas: parseReglas(cucutaProduccion),
          texto: jsonText(cucutaProduccion),
        ),
      );
      h.store = MemoryPicoYPlacaStore(vehiculo: Vehiculo.particular, digito: 7);
      await h.pump(
        tester,
        movilidad: {Movilidad.carro},
        saved: {...cucuta, 'mirador.text_size': 'max'},
        size: const Size(720, 2400),
      );
      expect(find.text(tresFranjas), findsOneWidget);
      expect(find.text(fuenteCucutaParticular), findsOneWidget);
      expect(tester.takeException(), isNull);
      final lista = tester.state<ScrollableState>(scrollable());
      final fin = lista.position.maxScrollExtent;
      for (var y = 0.0; y <= fin; y += 300) {
        lista.position.jumpTo(y);
        await tester.pump();
        expect(tester.takeException(), isNull);
      }
      for (final texto in find.byType(Text).evaluate()) {
        if (texto.findAncestorWidgetOfExactType<CkButton>() != null) continue;
        final r = texto.renderObject! as RenderParagraph;
        expect(r.didExceedMaxLines, isFalse, reason: r.text.toPlainText());
      }
    });
  });

  group('aire', () {
    testWidgets('bici and pie get the air big', (tester) async {
      h.location = FakeDeviceLocation(position: cercaDeLasFerias);
      await h.pump(tester, movilidad: {Movilidad.bici});
      expect(find.text('Aire para pedalear'), findsOneWidget);
      expect(find.byKey(const ValueKey('hoy-aire-fila')), findsNothing);
      await tapText(tester, 'Ver el aire cerca de ti');
      final bloque = find.byKey(const ValueKey('hoy-aire-grande'));
      expect(
        find.descendant(of: bloque, matching: find.text('38')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: bloque, matching: find.text('Buena')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('aire-barras')), findsOneWidget);
    });

    testWidgets('a walker reads "para caminar"', (tester) async {
      await h.pump(tester, movilidad: {Movilidad.pie});
      expect(find.text('Aire para caminar'), findsOneWidget);
    });

    testWidgets('with a bus the air is a row that opens the detail', (
      tester,
    ) async {
      h.location = FakeDeviceLocation(position: cercaDeLasFerias);
      await h.pump(tester);
      expect(find.byKey(const ValueKey('hoy-aire-grande')), findsNothing);
      final fila = find.byKey(const ValueKey('hoy-aire-fila'));
      expect(fila, findsOneWidget);
      await reveal(tester, fila);
      await tester.tap(fila);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('screen-aire')), findsOneWidget);
    });

    testWidgets('opening Hoy never asks for the location', (tester) async {
      await h.pump(tester, movilidad: {Movilidad.bici});
      expect(h.location!.requests, 0);
      expect(h.location!.reads, 0);
    });

    testWidgets('the air row shows the value and level once known', (
      tester,
    ) async {
      h.location = FakeDeviceLocation(position: cercaDeLasFerias);
      await h.pump(tester);
      await reveal(tester, find.byKey(const ValueKey('hoy-aire-fila')));
      await tester.tap(find.byKey(const ValueKey('hoy-aire-fila')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ver el aire cerca de ti'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      await reveal(tester, find.text('38 · Buena'));
    });

    testWidgets('a denied place offers to open the settings', (tester) async {
      h.location = FakeDeviceLocation(access: LocationAccess.deniedForever);
      await h.pump(tester, movilidad: {Movilidad.pie});
      await tapText(tester, 'Ver el aire cerca de ti');
      await reveal(
        tester,
        find.text(ubicacionMensaje(UbicacionProblema.denegadaSiempre)),
      );
      await tapText(tester, 'Abrir ajustes');
      expect(h.location!.settingsOpened, 1);
    });

    testWidgets('no station and a failed download say so', (tester) async {
      h.location = FakeDeviceLocation(
        position: const GeoPoint(6.2442, -75.5812),
      );
      await h.pump(tester, movilidad: {Movilidad.pie});
      await tapText(tester, 'Ver el aire cerca de ti');
      await reveal(tester, find.text(aireNoStationMessage));
    });

    testWidgets('a failed download says to try later', (tester) async {
      h.aire = FakeAireApi(
        onEstaciones: () async => throw const HoyServerError(),
      );
      await h.pump(tester, movilidad: {Movilidad.pie});
      await tapText(tester, 'Ver el aire cerca de ti');
      await reveal(tester, find.text(aireUnavailableMessage));
    });
  });

  group('common rows', () {
    testWidgets('mercado shows the product and its trend', (tester) async {
      h.mercado = FakeMercadoApi()
        ..onBoletin = () async => boletinDel('2026-10-01');
      await h.pump(tester);
      final fila = find.byKey(const ValueKey('hoy-mercado'));
      await reveal(tester, fila);
      expect(
        find.descendant(of: fila, matching: find.text('Tomate milano')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: fila, matching: find.text('▼ Bajó')),
        findsOneWidget,
      );
    });

    testWidgets('the pending queja says when it must be answered', (
      tester,
    ) async {
      final queja = QuejaEnviada(
        id: 1,
        tema: QuejaTema.salud,
        radicacion: DateTime(2026, 9, 20),
        entidad: 'Sanitas',
      );
      h.quejas = [queja];
      await h.pump(tester);
      final fila = find.byKey(const ValueKey('hoy-queja'));
      await reveal(tester, fila);
      final fecha = fechaEnPalabras(
        queja.plazo,
      ).replaceFirst(' de ${queja.plazo.year}', '');
      expect(find.text('Tu queja a Sanitas'), findsOneWidget);
      expect(find.text('Debe responderte el $fecha'), findsOneWidget);
    });

    testWidgets('no queja, no queja row', (tester) async {
      await h.pump(tester);
      expect(find.byKey(const ValueKey('hoy-queja')), findsNothing);
    });

    testWidgets('wifi is a row that keeps its search and results', (
      tester,
    ) async {
      await h.pump(tester);
      await reveal(tester, find.byKey(const ValueKey('hoy-wifi')));
      await tapWifi(tester);
      await reveal(tester, find.text('Parque de los Novios'));
      expect(find.text('Calle 63 # 45-10'), findsOneWidget);
      expect(find.text('Salón comunal'), findsNothing);
      expect(h.location!.requests, 1);
    });
  });

  group('the mover chip', () {
    testWidgets('names the chosen modes and opens the picker', (tester) async {
      await h.pump(tester, movilidad: {Movilidad.carro, Movilidad.bici});
      final chip = find.byKey(const ValueKey('hoy-modos'));
      expect(
        find.descendant(of: chip, matching: find.text('Carro · Bici')),
        findsOneWidget,
      );
      expect(tester.getSize(chip).height, greaterThanOrEqualTo(44));
      await tester.tap(chip);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('screen-movilidad')), findsOneWidget);
    });

    testWidgets('is a small pill, not a full-width box', (tester) async {
      await h.pump(tester, movilidad: {Movilidad.bus});
      final chip = find.byKey(const ValueKey('hoy-modos'));
      final ancho = tester.getSize(chip).width;
      final pantalla = tester.getSize(find.byType(Scaffold).first).width;
      expect(ancho, lessThan(pantalla / 2));
    });
  });

  group('Letra grande on a 360 dp phone', () {
    for (final (nombre, perfil) in [
      ('bus', {Movilidad.bus}),
      ('carro', {Movilidad.carro}),
      ('bici', {Movilidad.bici}),
    ]) {
      testWidgets('$nombre fits at Máxima', (tester) async {
        await loadFonts(tester);
        h.location = FakeDeviceLocation(position: cercaDeLasFerias);
        h.store = MemoryPicoYPlacaStore(
          vehiculo: Vehiculo.particular,
          digito: 6,
        );
        h.salidas = FakeSalidasApi(
          (_) async => [rutaEn('B12', 'Portal Norte', 9)],
        );
        await h.pump(
          tester,
          movilidad: perfil,
          saved: {'mirador.text_size': 'max'},
          size: const Size(720, 2400),
        );
        if (nombre == 'bici') {
          await tapText(tester, 'Ver el aire cerca de ti');
        }
        if (nombre == 'bus') {
          await ubicarParadero(tester);
          await tester.pumpAndSettle();
        }
        expect(tester.takeException(), isNull);
        final lista = tester.state<ScrollableState>(scrollable());
        final fin = lista.position.maxScrollExtent;
        for (var y = 0.0; y <= fin; y += 300) {
          lista.position.jumpTo(y);
          await tester.pump();
          expect(tester.takeException(), isNull);
        }
        for (final texto in find.byType(Text).evaluate()) {
          if (texto.findAncestorWidgetOfExactType<CkButton>() != null) continue;
          final r = texto.renderObject! as RenderParagraph;
          expect(r.didExceedMaxLines, isFalse, reason: r.text.toPlainText());
        }
      });
    }
  });
}
