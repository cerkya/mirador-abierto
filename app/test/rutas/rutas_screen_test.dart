import 'dart:async';
import 'dart:convert';

import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mirador/src/paraderos/device_location.dart';
import 'package:mirador/src/paraderos/geo.dart';
import 'package:mirador/src/paraderos/salidas_models.dart';
import 'package:mirador/src/rutas/rutas_api.dart';
import 'package:mirador/src/rutas/rutas_copy.dart';
import 'package:mirador/src/rutas/rutas_models.dart';
import 'package:mirador/src/rutas/rutas_resultados.dart';
import 'package:mirador/src/settings/settings.dart';
import 'package:mirador/src/ui/horario_tag.dart';
import 'package:mirador/src/ui/mirador_tokens.dart';

import 'rutas_harness.dart';
import 'rutas_json.dart';

Finder rutas() => find.byKey(const ValueKey('screen-rutas'));

Future<void> atrasDelSistema(WidgetTester tester) async {
  await tester.binding.handlePopRoute();
  await tester.pumpAndSettle();
}

const nbsp = '\u00A0';

void sinPuntoAlInicio(WidgetTester tester) {
  final parrafos = find.descendant(
    of: rutas(),
    matching: find.byType(RichText),
  );
  for (final element in parrafos.evaluate()) {
    final p = element.renderObject! as RenderParagraph;
    final texto = p.text.toPlainText();
    for (var i = 0; i < texto.length; i++) {
      if (texto[i] != '·') continue;
      var j = i - 1;
      while (j >= 0 && (texto[j] == ' ' || texto[j] == nbsp)) {
        j--;
      }
      expect(j, greaterThanOrEqualTo(0), reason: '«$texto» starts with ·');
      final punto = p
          .getBoxesForSelection(
            TextSelection(baseOffset: i, extentOffset: i + 1),
          )
          .first;
      final antes = p
          .getBoxesForSelection(
            TextSelection(baseOffset: j, extentOffset: j + 1),
          )
          .first;
      expect(
        punto.top,
        lessThan(antes.bottom),
        reason: '«$texto» starts a line with ·',
      );
    }
  }
}

void main() {
  group('entry', () {
    testWidgets('Moverme starts with the card and opens the planner', (
      tester,
    ) async {
      final h = RutasHarness(recientes: ['troncal-02000', 'zonal-001A00']);
      await h.pump(tester);
      await h.moverme(tester);
      expect(find.text('¿A dónde vas?'), findsOneWidget);
      expect(find.text('Lugar, estación o paradero'), findsOneWidget);
      expect(find.byKey(const ValueKey('reciente-troncal-02000')), findsOne);
      expect(find.byKey(const ValueKey('reciente-zonal-001A00')), findsOne);
      final card = tester.getTopLeft(
        find.byKey(const ValueKey('moverme-donde-vas')),
      );
      final titulo = tester.getBottomLeft(find.text('Paraderos cerca de ti'));
      expect(card.dy, greaterThan(titulo.dy));
      expect(card.dy, lessThan(titulo.dy + 40));
      await tester.tap(find.byKey(const ValueKey('donde-vas-campo')));
      await tester.pumpAndSettle();
      expect(rutas(), findsOneWidget);
      expect(h.api.calls, isEmpty);
      await atrasDelSistema(tester);
      expect(rutas(), findsNothing);
      expect(find.byKey(const ValueKey('screen-moverme')), findsOneWidget);
    });

    testWidgets('shows at most 3 recent chips', (tester) async {
      final h = RutasHarness(
        recientes: [
          'troncal-02000',
          'zonal-001A00',
          'troncal-09100',
          'zonal-200A00',
        ],
      );
      await h.pump(tester);
      await h.moverme(tester);
      expect(find.byKey(const ValueKey('reciente-zonal-200A00')), findsNothing);
      expect(find.byKey(const ValueKey('reciente-troncal-09100')), findsOne);
    });

    testWidgets('a recent chip plans in one tap', (tester) async {
      final h = RutasHarness(recientes: ['troncal-02000']);
      await h.pump(tester);
      await h.moverme(tester);
      await tester.tap(find.byKey(const ValueKey('reciente-troncal-02000')));
      await tester.pumpAndSettle();
      expect(h.api.calls, [('troncal-07009', 'troncal-02000')]);
      expect(find.text('Llega primero'), findsOneWidget);
    });

    testWidgets('the card is hidden while the stops file is missing', (
      tester,
    ) async {
      final h = RutasHarness(conArchivo: false);
      await h.pump(tester);
      await h.moverme(tester);
      expect(find.text('¿A dónde vas?'), findsNothing);
    });

    testWidgets('the next bus minutes stay above the fold at 360×800', (
      tester,
    ) async {
      final h = RutasHarness(recientes: ['troncal-02000', 'zonal-001A00']);
      await h.pump(
        tester,
        onSalidas: (id) => id == 'troncal-07009'
            ? [
                RutaSalidas(
                  ruta: 'B13',
                  hacia: 'Portal Norte',
                  salidas: [utc(21, 9)],
                  anteriores: const ['Calle 63'],
                ),
              ]
            : const [],
      );
      await h.moverme(tester);
      final minutos = find.byKey(const ValueKey('proximo-minutos'));
      expect(minutos, findsOneWidget);
      expect(tester.getBottomLeft(minutos).dy, lessThan(800 - 64));
    });

    testWidgets('Hoy has the field-button under «Tu próximo bus»', (
      tester,
    ) async {
      final h = RutasHarness();
      await h.pump(tester, size: const Size(360, 2400));
      final boton = find.byKey(const ValueKey('hoy-donde-vas'));
      expect(boton, findsOneWidget);
      expect(
        tester.getTopLeft(boton).dy,
        greaterThan(tester.getTopLeft(find.text('Tu próximo bus')).dy),
      );
      await tester.tap(boton);
      await tester.pumpAndSettle();
      expect(rutas(), findsOneWidget);
      await atrasDelSistema(tester);
      expect(rutas(), findsNothing);
      expect(find.byKey(const ValueKey('screen-hoy')), findsOneWidget);
    });

    testWidgets('Hoy has no field-button when bus is not chosen', (
      tester,
    ) async {
      final h = RutasHarness();
      await h.pump(
        tester,
        size: const Size(360, 2400),
        movilidad: const {Movilidad.carro},
      );
      expect(find.byKey(const ValueKey('hoy-donde-vas')), findsNothing);
    });
  });

  group('search', () {
    testWidgets('«iserra» shows one row with 3 paraderos, sending nothing', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final h = RutasHarness();
      await h.pump(tester);
      await h.abrirPlanner(tester);
      await h.escribir(tester, 'iserra');
      expect(find.byKey(const ValueKey('rutas-lugar-zonal-001A00')), findsOne);
      expect(find.textContaining('3 paraderos'), findsOneWidget);
      expect(
        find.bySemanticsLabel(
          'Paradero C.C. Iserra 100, AC 100 con KR 54, 3 paraderos',
        ),
        findsOneWidget,
      );
      expect(h.api.calls, isEmpty);
      semantics.dispose();
    });
  });

  group('results', () {
    Future<RutasHarness> planear(WidgetTester tester) async {
      final h = RutasHarness();
      await h.pump(tester);
      await h.abrirPlanner(tester);
      await h.escribir(tester, 'portal norte');
      await h.elegir(tester, 'troncal-02000');
      return h;
    }

    testWidgets('the first option is open with every part of 1C', (
      tester,
    ) async {
      await planear(tester);
      final sal = utc(21, 8);
      expect(find.text('Llega primero'), findsOneWidget);
      expect(find.text('Sal a las ${horaCorta(sal)} (en 8 min)'), findsOne);
      expect(find.text('Llegas a las ${horaCorta(utc(21, 47))}'), findsOne);
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('rutas-total-1')))
            .textSpan!
            .toPlainText(),
        '39 min',
      );
      expect(
        find.text('1 transbordo$nbsp· 4${nbsp}min${nbsp}a${nbsp}pie'),
        findsOneWidget,
      );
      expect(find.text('Camina 1 min hasta Calle 72'), findsOneWidget);
      expect(find.text('TransMilenio'), findsOneWidget);
      expect(find.text('hacia Portal Norte'), findsWidgets);
      expect(
        find.text('Sube en Calle 72$nbsp· 6${nbsp}paradas$nbsp· 14${nbsp}min'),
        findsOne,
      );
      expect(find.text('Bájate en Calle 127'), findsOneWidget);
      expect(find.text('SITP'), findsOneWidget);
      expect(find.text('Llegas a Portal Norte'), findsOneWidget);
      expect(find.text('Bájate en Portal Norte'), findsNothing);
    });

    testWidgets('pills keep their natural width', (tester) async {
      await planear(tester);
      final card = tester.getSize(find.byKey(const ValueKey('rutas-opcion-1')));
      final pills = find.descendant(
        of: find.byKey(const ValueKey('rutas-opcion-1')),
        matching: find.byType(RutaPill),
      );
      expect(pills, findsWidgets);
      for (final pill in pills.evaluate()) {
        expect(pill.size!.width, lessThan(card.width / 2));
      }
    });

    testWidgets('no line starts with «·», in results and search', (
      tester,
    ) async {
      final h = RutasHarness();
      await h.pump(tester, size: const Size(412, 800));
      await h.abrirPlanner(tester);
      await h.escribir(tester, 'portal norte');
      await h.elegir(tester, 'troncal-02000');
      sinPuntoAlInicio(tester);
      final otra = find.byKey(const ValueKey('rutas-opcion-2'));
      await h.reveal(tester, otra);
      await tester.tap(otra);
      await tester.pumpAndSettle();
      sinPuntoAlInicio(tester);
      tester
          .state<ScrollableState>(
            find
                .descendant(of: rutas(), matching: find.byType(Scrollable))
                .first,
          )
          .position
          .jumpTo(0);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('rutas-fila-hasta')));
      await tester.pumpAndSettle();
      await h.escribir(tester, 'iserra');
      sinPuntoAlInicio(tester);
    });

    testWidgets('a collapsed row leads with «hh:mm – hh:mm» and the minutes', (
      tester,
    ) async {
      final h = await planear(tester);
      final otra = find.byKey(const ValueKey('rutas-opcion-2'));
      await h.reveal(tester, otra);
      expect(
        find.descendant(
          of: otra,
          matching: find.text(
            '${horaCorta(utc(21, 13))} – ${horaCorta(utc(21, 55))}',
          ),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: otra, matching: find.text('42${nbsp}min')),
        findsOneWidget,
      );
    });

    testWidgets('the rail is dotted while waiting at a transfer', (
      tester,
    ) async {
      final h = RutasHarness();
      await h.pump(tester);
      await h.abrirPlanner(tester);
      final body = rutasBody();
      final tramos =
          ((body['opciones']! as List).first as Map)['tramos'] as List;
      tramos[2] = caminar(2, 'troncal-09100', 'Calle 127');
      ((tramos[3] as Map)['sube'] as Map)['nombre'] = 'Calle 127';
      h.api.onPlan = (_, _) async => parseRutas(jsonEncode(body));
      await h.escribir(tester, 'portal norte');
      await h.elegir(tester, 'troncal-02000');
      RenderObject riel(int paso) => tester.renderObject(
        find.descendant(
          of: find.byKey(ValueKey('rutas-paso-$paso')),
          matching: find.byType(CustomPaint),
        ),
      );
      expect(find.text('Bájate en Calle 127'), findsOneWidget);
      expect(riel(2), paints..rrect());
      expect(riel(3), isNot(paints..rrect()));
      expect(riel(3), paints..circle(radius: 1.6));
    });

    testWidgets('the GPS caption shows only with a position', (tester) async {
      final h = await planear(tester);
      expect(find.text('El paradero más cercano a ti'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('rutas-fila-desde')));
      await tester.pumpAndSettle();
      await h.escribir(tester, 'av chile');
      await h.elegir(tester, 'troncal-07103');
      expect(find.text('Av. Chile'), findsWidgets);
      expect(find.text('El paradero más cercano a ti'), findsNothing);
    });

    testWidgets('back cancels an edit and returns to the results', (
      tester,
    ) async {
      final h = await planear(tester);
      final llamadas = h.api.calls.length;
      await tester.tap(find.byKey(const ValueKey('rutas-fila-desde')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('rutas-campo-desde')), findsOne);
      await atrasDelSistema(tester);
      expect(rutas(), findsOneWidget);
      expect(find.byKey(const ValueKey('rutas-campo-desde')), findsNothing);
      expect(find.text('Llega primero'), findsOneWidget);
      expect(find.text('Calle 72'), findsWidgets);
      expect(h.api.calls, hasLength(llamadas));
      await tester.tap(find.byKey(const ValueKey('rutas-fila-hasta')));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(rutas(), findsOneWidget);
      expect(find.text('Llega primero'), findsOneWidget);
      await atrasDelSistema(tester);
      expect(rutas(), findsNothing);
    });

    testWidgets('the others are collapsed rows that open on tap', (
      tester,
    ) async {
      final h = await planear(tester);
      expect(find.text('Otras opciones'), findsOneWidget);
      expect(find.text('Alimentador'), findsNothing);
      final otra = find.byKey(const ValueKey('rutas-opcion-2'));
      await h.reveal(tester, otra);
      expect(tester.getSize(otra).height, greaterThanOrEqualTo(64));
      await tester.tap(otra);
      await tester.pumpAndSettle();
      expect(find.text('Alimentador'), findsOneWidget);
    });

    testWidgets('a bus with no hacia and no route code still reads', (
      tester,
    ) async {
      final h = RutasHarness();
      await h.pump(tester);
      await h.abrirPlanner(tester);
      final body = rutasBody();
      final tramos =
          ((body['opciones']! as List).first as Map)['tramos'] as List;
      (tramos[1] as Map<String, Object?>)
        ..remove('hacia')
        ..['ruta'] = '';
      h.api.onPlan = (_, _) async => parseRutas(jsonEncode(body));
      await h.escribir(tester, 'portal norte');
      await h.elegir(tester, 'troncal-02000');
      expect(tester.takeException(), isNull);
      expect(
        find.text('Sube en Calle 72$nbsp· 6${nbsp}paradas$nbsp· 14${nbsp}min'),
        findsOne,
      );
      expect(find.text('TransMilenio'), findsWidgets);
      expect(find.textContaining('hacia'), findsOneWidget);
      expect(find.text('hacia Portal Norte'), findsOneWidget);
    });

    testWidgets('the timetable note and tag show, no time is green', (
      tester,
    ) async {
      await planear(tester);
      expect(find.text('Son horarios, no tiempos en vivo.'), findsOneWidget);
      expect(
        find.descendant(of: rutas(), matching: find.byType(HorarioTag)),
        findsOneWidget,
      );
      expect(
        tester
            .widget<HorarioTag>(
              find.descendant(of: rutas(), matching: find.byType(HorarioTag)),
            )
            .onCard,
        isTrue,
      );
      final context = tester.element(rutas());
      final verdes = {context.mirador.statusGreen, context.ck.accentSuccess};
      for (final t in tester.widgetList<Text>(
        find.descendant(of: rutas(), matching: find.byType(Text)),
      )) {
        expect(verdes, isNot(contains(t.style?.color)), reason: t.data);
      }
    });

    testWidgets('a chosen «Desde» sends only the two ids', (tester) async {
      final h = await planear(tester);
      final body = rutasBody();
      body['opciones'] = [(body['opciones']! as List)[1]];
      h.api.onPlan = (_, _) async => parseRutas(jsonEncode(body));
      await tester.tap(find.byKey(const ValueKey('rutas-fila-desde')));
      await tester.pumpAndSettle();
      await h.escribir(tester, 'av chile');
      await h.elegir(tester, 'troncal-07103');
      expect(h.api.calls.last, ('troncal-07103', 'troncal-02000'));
      expect(find.text('Sale a las ${horaCorta(utc(21, 1))}'), findsOne);
      expect(find.text('Llegas a las ${horaCorta(utc(21, 50))}'), findsOne);
      expect(find.text('Llega primero'), findsNothing);
    });
  });

  group('states', () {
    Future<RutasHarness> abierto(WidgetTester tester) async {
      final h = RutasHarness();
      await h.pump(tester);
      await h.abrirPlanner(tester);
      return h;
    }

    Future<void> planear(WidgetTester tester, RutasHarness h) async {
      await h.escribir(tester, 'portal norte');
      await h.elegir(tester, 'troncal-02000');
    }

    testWidgets('search, empty', (tester) async {
      await abierto(tester);
      expect(
        find.text(
          'Escribe una estación, un paradero o un cruce. Por ejemplo: '
          'Portal Norte, o calle 72 con 11.',
        ),
        findsOneWidget,
      );
      expect(
        find.text(
          'Lo que escribes se queda en tu teléfono. Solo enviamos el código '
          'de dos paraderos: si eliges un lugar, el del paradero más cercano.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('search, no match', (tester) async {
      final h = await abierto(tester);
      await h.escribir(tester, 'unicentro');
      expect(
        find.text(
          'No encontramos “unicentro”. La lista de lugares aún no está en '
          'tu teléfono: conéctate a internet y vuelve a intentar, o busca '
          'una estación, un paradero o un cruce.',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('Lo que escribes'), findsNothing);
    });

    testWidgets('same stop both ends', (tester) async {
      final h = await abierto(tester);
      await h.escribir(tester, 'calle 72');
      await h.elegir(tester, 'troncal-07009');
      expect(
        find.text('Ese es el paradero de donde sales. Elige otro destino.'),
        findsOneWidget,
      );
      expect(h.api.calls, isEmpty);
    });

    testWidgets('no origin, then locating', (tester) async {
      final h = RutasHarness(conUbicacion: false);
      await h.pump(tester);
      await h.abrirPlanner(tester);
      await planear(tester, h);
      expect(find.text('Elige desde dónde sales'), findsOneWidget);
      expect(find.text('Usar mi ubicación'), findsOneWidget);
      h.location.holdCurrent = Completer<void>();
      await tester.tap(find.text('Usar mi ubicación'));
      await tester.pump();
      await tester.pump();
      expect(find.text('Buscando dónde estás…'), findsOneWidget);
      h.location.holdCurrent!.complete();
      await tester.pumpAndSettle();
      expect(h.api.calls, [('troncal-07009', 'troncal-02000')]);
    });

    for (final (access, mensaje, ajustes) in [
      (
        LocationAccess.denied,
        'No pudimos usar tu ubicación. Toca el botón e intenta otra vez.',
        false,
      ),
      (
        LocationAccess.deniedForever,
        'Mirador no tiene permiso para usar tu ubicación. Puedes darlo en '
            'Ajustes del teléfono.',
        true,
      ),
      (
        LocationAccess.serviceOff,
        'El GPS de tu teléfono está apagado. Préndelo y vuelve a intentar.',
        false,
      ),
      (null, 'No pudimos saber dónde estás. Intenta otra vez.', false),
    ]) {
      testWidgets('location problem: $mensaje', (tester) async {
        final h = RutasHarness(conUbicacion: false);
        await h.pump(tester);
        await h.abrirPlanner(tester);
        await planear(tester, h);
        if (access == null) {
          h.location.position = null;
        } else {
          h.location.access = access;
        }
        await tester.tap(find.text('Usar mi ubicación'));
        await tester.pumpAndSettle();
        expect(find.text(mensaje), findsOneWidget);
        expect(
          find.widgetWithText(CkButton, 'Abrir ajustes'),
          ajustes ? findsOneWidget : findsNothing,
        );
        if (ajustes) {
          await tester.tap(find.widgetWithText(CkButton, 'Abrir ajustes'));
          await tester.pumpAndSettle();
          expect(h.location.settingsOpened, 1);
        }
      });
    }

    testWidgets('out of coverage, person', (tester) async {
      final h = RutasHarness(conUbicacion: false);
      await h.pump(tester);
      await h.abrirPlanner(tester);
      await planear(tester, h);
      h.location.position = const GeoPoint(10.4, -75.5);
      await tester.tap(find.text('Usar mi ubicación'));
      await tester.pumpAndSettle();
      expect(
        find.text(
          'No encontramos paraderos cerca de ti. Por ahora solo mostramos '
          'los de Bogotá.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('loading uses the skeleton and a live message', (tester) async {
      final h = await abierto(tester);
      final answer = Completer<RutasRespuesta>();
      h.api.onPlan = (_, _) => answer.future;
      await h.escribir(tester, 'portal norte');
      await tester.tap(find.byKey(const ValueKey('rutas-lugar-troncal-02000')));
      await tester.pump();
      await tester.pump();
      expect(find.text('Buscando la mejor ruta…'), findsOneWidget);
      expect(find.byType(CkSkeletonGroup), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      answer.complete(parseRutas(jsonEncode(rutasBody())));
      await tester.pumpAndSettle();
    });

    for (final (motivo, mensaje, accion) in [
      (
        'sin_ruta',
        'No encontramos una ruta en bus entre estos dos paraderos. Prueba con '
            'una estación o un paradero cercano.',
        'Cambiar destino',
      ),
      (
        'sin_servicio',
        'No vemos buses programados para este viaje a esta hora.',
        'Cambiar destino',
      ),
      (
        'a_pie',
        'Estos paraderos están cerca. Llegas más rápido caminando.',
        null,
      ),
      (
        'fuera_de_cobertura',
        'Todavía no tenemos rutas para este paradero. Prueba con otro '
            'cercano.',
        'Cambiar destino',
      ),
    ]) {
      testWidgets('motivo $motivo', (tester) async {
        final h = await abierto(tester);
        h.api.onPlan = (_, _) async =>
            parseRutas(jsonEncode(sinOpciones(motivo)));
        await planear(tester, h);
        expect(find.text(mensaje), findsOneWidget);
        if (accion == null) {
          expect(find.byType(CkButton), findsNothing);
        } else {
          expect(
            tester
                .widget<CkButton>(find.widgetWithText(CkButton, accion))
                .variant,
            CkButtonVariant.primary,
          );
          await tester.tap(find.widgetWithText(CkButton, accion));
          await tester.pumpAndSettle();
          expect(find.byKey(const ValueKey('rutas-campo-hasta')), findsOne);
        }
      });
    }

    for (final (nombre, error, mensaje) in [
      (
        '404 paradero_no_encontrado',
        const RutasParaderoNoEncontrado(),
        'Todavía no tenemos rutas para este paradero. Prueba con otro '
            'cercano.',
      ),
      (
        'offline',
        const RutasOffline(),
        'Sin conexión. No pudimos buscar la ruta.',
      ),
      (
        'error',
        const RutasFallo(),
        'No pudimos buscar la ruta. Intenta en un momento.',
      ),
    ]) {
      testWidgets(nombre, (tester) async {
        final h = await abierto(tester);
        h.api.onPlan = (_, _) async => throw error;
        await planear(tester, h);
        expect(find.text(mensaje), findsOneWidget);
        final accion = error is RutasParaderoNoEncontrado
            ? 'Cambiar destino'
            : 'Reintentar';
        expect(find.widgetWithText(CkButton, accion), findsOneWidget);
        expect(
          tester
              .widget<CkButton>(find.widgetWithText(CkButton, accion))
              .variant,
          CkButtonVariant.primary,
        );
        if (accion == 'Reintentar') {
          h.api.onPlan = (_, _) async => parseRutas(jsonEncode(rutasBody()));
          await tester.tap(find.widgetWithText(CkButton, accion));
          await tester.pumpAndSettle();
          expect(find.text('Llega primero'), findsOneWidget);
        }
      });
    }

    testWidgets('none catchable asks to retry', (tester) async {
      final h = await abierto(tester);
      h.reloj = utc(21, 30);
      await planear(tester, h);
      expect(
        find.text(
          'Los buses de este viaje salen antes de que alcances a llegar al '
          'paradero. Intenta de nuevo en unos minutos.',
        ),
        findsOneWidget,
      );
      expect(find.widgetWithText(CkButton, 'Reintentar'), findsOneWidget);
    });
  });

  group('Escuchar', () {
    testWidgets('reads the first option step by step, Parar, stops on back', (
      tester,
    ) async {
      final h = RutasHarness();
      await h.pump(tester);
      await h.abrirPlanner(tester);
      await h.escribir(tester, 'portal norte');
      await h.elegir(tester, 'troncal-02000');
      await tester.tap(find.byKey(const ValueKey('rutas-escuchar')));
      await tester.pumpAndSettle();
      final leido = h.speaker.spoken.last;
      expect(leido, contains('Opción 1, llega primero. 39 minutos.'));
      expect(leido, contains('Paso 1 de 6. Camina 1 minuto hasta Calle 72.'));
      expect(
        leido,
        contains(
          'Paso 2 de 6. ${horaCorta(utc(21, 9))}. Toma el TransMilenio B13 '
          'hacia Portal Norte en Calle 72. 6 paradas, 14 minutos.',
        ),
      );
      expect(find.text('Parar'), findsOneWidget);
      final stops = h.speaker.stops;
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(rutas(), findsNothing);
      expect(h.speaker.stops, greaterThan(stops));
    });
  });

  group('accessibility', () {
    testWidgets('⇅ is a labelled button and option 1 reads as §4', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final h = RutasHarness();
      await h.pump(tester);
      await h.abrirPlanner(tester);
      expect(find.byTooltip('Intercambiar origen y destino'), findsOneWidget);
      await h.escribir(tester, 'portal norte');
      await h.elegir(tester, 'troncal-02000');
      expect(
        find.bySemanticsLabel(
          'Opción 1, llega primero. 39 minutos. Sal a las '
          '${horaCorta(utc(21, 8))}. Llegas a las ${horaCorta(utc(21, 47))}. '
          'Un transbordo. 4 minutos a pie. Es un horario.',
        ),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(
          'Paso 2 de 6. ${horaCorta(utc(21, 9))}. Toma el TransMilenio B13 '
          'hacia Portal Norte en Calle 72. 6 paradas, 14 minutos.',
        ),
        findsOneWidget,
      );
      semantics.dispose();
    });

    testWidgets('every row a screen reader lands on can be activated', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final h = RutasHarness();
      await h.pump(tester);
      await h.moverme(tester);
      expect(
        tester.getSemantics(find.byKey(const ValueKey('donde-vas-campo'))),
        matchesSemantics(
          label: '¿A dónde vas? Lugar, estación o paradero',
          isButton: true,
          hasTapAction: true,
        ),
      );
      await h.abrirPlanner(tester);
      expect(
        tester.getSemantics(find.byKey(const ValueKey('rutas-fila-desde'))),
        matchesSemantics(
          label: 'Desde, Calle 72, el paradero más cercano a ti',
          isButton: true,
          hasTapAction: true,
        ),
      );
      await h.escribir(tester, 'iserra');
      expect(
        tester.getSemantics(
          find.byKey(const ValueKey('rutas-lugar-zonal-001A00')),
        ),
        matchesSemantics(
          label: 'Paradero C.C. Iserra 100, AC 100 con KR 54, 3 paraderos',
          isButton: true,
          hasTapAction: true,
        ),
      );
      await h.escribir(tester, 'portal norte');
      await h.elegir(tester, 'troncal-02000');
      final otra = find.byKey(const ValueKey('rutas-opcion-2'));
      await h.mostrar(tester, otra);
      final nodo = tester.getSemantics(
        find.descendant(of: otra, matching: find.byType(InkWell)).first,
      );
      expect(nodo.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
      expect(nodo.label, startsWith('Opción 2.'));
      semantics.dispose();
    });

    for (final theme in [ThemeChoice.light, ThemeChoice.dark]) {
      testWidgets('Máxima at 360 dp, ${theme.name}: nothing overflows', (
        tester,
      ) async {
        final h = RutasHarness(recientes: ['troncal-02000', 'zonal-001A00']);
        await h.pump(tester, textSize: TextSize.max, theme: theme);
        await h.moverme(tester);
        expect(tester.takeException(), isNull);
        await h.mostrar(tester, find.byKey(const ValueKey('donde-vas-campo')));
        await tester.tap(find.byKey(const ValueKey('donde-vas-campo')));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await h.escribir(tester, 'iserra');
        expect(tester.takeException(), isNull);
        await h.escribir(tester, 'portal norte');
        await h.elegir(tester, 'troncal-02000');
        expect(tester.takeException(), isNull);
        final otra = find.byKey(const ValueKey('rutas-opcion-2'));
        await h.mostrar(tester, otra);
        await tester.tap(otra);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        tester
            .state<ScrollableState>(
              find
                  .descendant(of: rutas(), matching: find.byType(Scrollable))
                  .first,
            )
            .position
            .jumpTo(0);
        await tester.pumpAndSettle();
        h.api.onPlan = (_, _) async => throw const RutasOffline();
        await tester.tap(find.byKey(const ValueKey('rutas-intercambiar')));
        await tester.pumpAndSettle();
        expect(find.text('Sin conexión. No pudimos buscar la ruta.'), findsOne);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('at «Grande» the search hint wraps above the field', (
      tester,
    ) async {
      final h = RutasHarness();
      await h.pump(tester, textSize: TextSize.large);
      await h.abrirPlanner(tester);
      expect(
        find.descendant(
          of: find.byType(CkInput),
          matching: find.text('Lugar, estación o paradero'),
        ),
        findsNothing,
      );
      expect(find.text('Lugar, estación o paradero'), findsOneWidget);
    });

    testWidgets('the rail stacks times above the steps from any larger text', (
      tester,
    ) async {
      late bool grande;
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(1.1)),
          child: Builder(
            builder: (context) {
              grande = textoGrande(context);
              return const SizedBox();
            },
          ),
        ),
      );
      expect(grande, isTrue);
    });

    test('the walking minutes never leave «pie» alone', () {
      expect(caminataTexto(17), '17\u00A0min\u00A0a\u00A0pie');
    });

    testWidgets('the phone\'s own scale at 2.0 does not overflow', (
      tester,
    ) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final h = RutasHarness();
      await h.pump(tester);
      await h.abrirPlanner(tester);
      await h.escribir(tester, 'portal norte');
      await h.elegir(tester, 'troncal-02000');
      expect(tester.takeException(), isNull);
    });
  });
}
