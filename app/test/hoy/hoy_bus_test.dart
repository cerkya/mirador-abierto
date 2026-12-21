import 'dart:async';

import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mirador/src/hoy/hoy_bus.dart';
import 'package:mirador/src/paraderos/device_location.dart';
import 'package:mirador/src/paraderos/paraderos_catalog.dart';
import 'package:mirador/src/paraderos/salidas_api.dart';
import 'package:mirador/src/paraderos/salidas_models.dart';

import '../paraderos/fakes.dart';
import '../paraderos/salidas_fakes.dart';
import 'hoy_harness.dart';

void main() {
  late HoyHarness h;

  setUp(() {
    h = HoyHarness();
  });

  Finder bloque() => find.byKey(const ValueKey('hoy-bus'));

  Finder enBloque(Finder f) => find.descendant(of: bloque(), matching: f);

  String minutos(WidgetTester tester) => tester
      .widget<Text>(enBloque(find.byKey(const ValueKey('hoy-bus-minutos'))))
      .data!;

  void conPermiso() => h.location = FakeDeviceLocation(
    position: avChile,
    checked: LocationAccess.granted,
  );

  void bus9() => h.salidas = FakeSalidasApi(
    (_) async => [rutaEn('B12', 'Portal Norte', 9)],
  );

  RutaSalidas b12DesdeAhora(int minutos) => RutaSalidas(
    ruta: 'B12',
    hacia: 'Portal Norte',
    salidas: [h.ahora.add(Duration(minutes: minutos))],
  );

  Future<void> volver(WidgetTester tester) async {
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
  }

  void sinAnimaciones(WidgetTester tester) {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
  }

  group('next bus on launch', () {
    testWidgets('with the permission given the bus shows with no tap', (
      tester,
    ) async {
      conPermiso();
      bus9();
      await h.pump(tester);
      expect(minutos(tester), '9');
      expect(enBloque(find.text('B12')), findsOneWidget);
      expect(h.location!.requests, 0);
      expect(h.location!.reads, greaterThanOrEqualTo(1));
      expect(
        h.salidas!.asked,
        everyElement(matches(RegExp(r'^(troncal|zonal)-[0-9A-Z]+$'))),
      );
    });

    testWidgets('without it the block is a Usar mi ubicación control', (
      tester,
    ) async {
      bus9();
      await h.pump(tester);
      final boton = enBloque(
        find.widgetWithText(CkButton, 'Usar mi ubicación'),
      );
      expect(boton, findsOneWidget);
      expect(find.text('Abre Moverme para ver tu paradero'), findsNothing);
      expect(h.location!.requests, 0);
      await reveal(tester, boton);
      await tester.tap(boton);
      await tester.pumpAndSettle();
      expect(h.location!.requests, 1);
      expect(minutos(tester), '9');
    });

    testWidgets('the saved stop shows at launch when the location fails', (
      tester,
    ) async {
      h.location = FakeDeviceLocation(
        position: null,
        checked: LocationAccess.granted,
      );
      h.ultima = MemoryUltimaParadaStore('troncal-04000');
      bus9();
      await h.pump(tester);
      expect(enBloque(find.textContaining('desde Portal 80')), findsOneWidget);
      expect(h.salidas!.asked.first, 'troncal-04000');
    });
  });

  group('the minutes count down', () {
    testWidgets('every 30 seconds and back in the foreground', (tester) async {
      conPermiso();
      bus9();
      await h.pump(tester);
      expect(minutos(tester), '9');
      h.ahora = reloj.add(const Duration(minutes: 2));
      await tester.pump(const Duration(seconds: 30));
      expect(minutos(tester), '7');
      h.ahora = reloj.add(const Duration(minutes: 3));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(minutos(tester), '6');
    });
  });

  group('the departures stay current', () {
    testWidgets('back in the foreground after two hours it asks again', (
      tester,
    ) async {
      conPermiso();
      h.salidas = FakeSalidasApi((_) async => [b12DesdeAhora(9)]);
      await h.pump(tester);
      expect(minutos(tester), '9');
      final primeras = h.salidas!.asked.length;
      h.ahora = reloj.add(const Duration(hours: 2));
      await volver(tester);
      expect(h.salidas!.asked.length, primeras * 2);
      expect(minutos(tester), '9');
      expect(find.text(busSinSalidas), findsNothing);
    });

    testWidgets('back after a minute it keeps the answer it has', (
      tester,
    ) async {
      conPermiso();
      bus9();
      await h.pump(tester);
      final primeras = h.salidas!.asked.length;
      h.ahora = reloj.add(const Duration(minutes: 1));
      await volver(tester);
      expect(h.salidas!.asked.length, primeras);
      expect(minutos(tester), '8');
    });

    testWidgets('when every bus has gone it asks once', (tester) async {
      conPermiso();
      var conBuses = true;
      h.salidas = FakeSalidasApi(
        (_) async => conBuses ? [b12DesdeAhora(9)] : const [],
      );
      await h.pump(tester);
      final primeras = h.salidas!.asked.length;
      h.ahora = reloj.add(const Duration(minutes: 3));
      await tester.pump(const Duration(seconds: 30));
      await tester.pumpAndSettle();
      expect(h.salidas!.asked.length, primeras);
      conBuses = false;
      h.ahora = reloj.add(const Duration(minutes: 20));
      await tester.pump(const Duration(seconds: 30));
      await tester.pumpAndSettle();
      expect(h.salidas!.asked.length, primeras * 2);
      expect(enBloque(find.text(busSinSalidas)), findsOneWidget);
      await tester.pump(const Duration(seconds: 30));
      await tester.pumpAndSettle();
      expect(h.salidas!.asked.length, primeras * 2);
    });

    testWidgets('the countdown is not announced on every tick', (tester) async {
      final semantics = tester.ensureSemantics();
      conPermiso();
      bus9();
      await h.pump(tester);
      final cuenta = find.byWidgetPredicate(
        (w) =>
            w is Semantics &&
            (w.properties.label ?? '').startsWith('Tu próximo bus pasa en'),
      );
      expect(cuenta, findsOneWidget);
      expect(tester.getSemantics(cuenta), isSemantics(isLiveRegion: false));
      semantics.dispose();
    });
  });

  group('failure is visible', () {
    testWidgets('a skeleton while loading, then the offline message', (
      tester,
    ) async {
      sinAnimaciones(tester);
      conPermiso();
      final respuesta = Completer<List<RutaSalidas>>();
      h.salidas = FakeSalidasApi((_) => respuesta.future);
      await h.pump(tester);
      expect(enBloque(find.byType(CkSkeletonGroup)), findsOneWidget);
      respuesta.completeError(const SalidasOffline());
      await tester.pumpAndSettle();
      expect(enBloque(find.byType(CkSkeletonGroup)), findsNothing);
      expect(
        enBloque(find.text('Sin conexión. No pudimos consultar los horarios.')),
        findsOneWidget,
      );
      expect(
        enBloque(find.widgetWithText(CkButton, 'Reintentar')),
        findsOneWidget,
      );
    });

    testWidgets('a server without times says so and Reintentar recovers', (
      tester,
    ) async {
      conPermiso();
      var falla = true;
      h.salidas = FakeSalidasApi((_) async {
        if (falla) throw const SalidasUnavailable();
        return [rutaEn('B12', 'Portal Norte', 9)];
      });
      await h.pump(tester);
      expect(
        enBloque(
          find.text(
            'No pudimos consultar los horarios. Intenta en un momento.',
          ),
        ),
        findsOneWidget,
      );
      falla = false;
      final boton = enBloque(find.widgetWithText(CkButton, 'Reintentar'));
      await reveal(tester, boton);
      await tester.tap(boton);
      await tester.pumpAndSettle();
      expect(minutos(tester), '9');
    });
  });

  group('every failure offers Reintentar', () {
    testWidgets('no buses in the next hour and a half offers Reintentar', (
      tester,
    ) async {
      conPermiso();
      var hay = false;
      h.salidas = FakeSalidasApi(
        (_) async => hay ? [rutaEn('B12', 'Portal Norte', 9)] : const [],
      );
      await h.pump(tester);
      expect(enBloque(find.text(busSinSalidas)), findsOneWidget);
      final primeras = h.salidas!.asked.length;
      hay = true;
      final boton = enBloque(find.widgetWithText(CkButton, 'Reintentar'));
      await reveal(tester, boton);
      await tester.tap(boton);
      await tester.pumpAndSettle();
      expect(h.salidas!.asked.length, primeras * 2);
      expect(minutos(tester), '9');
    });

    testWidgets('the stop list offline uses the same Reintentar', (
      tester,
    ) async {
      conPermiso();
      bus9();
      final catalogo = FakeParaderosCatalog(
        onRefresh: () async => const ParaderosUnreachable(),
      );
      h.paraderos = catalogo;
      await h.pump(tester);
      expect(enBloque(find.text('Intentar otra vez')), findsNothing);
      catalogo.onRefresh = () async {
        catalogo.index = await sampleIndex();
        return ParaderosUpdated(catalogo.index!);
      };
      final boton = enBloque(find.widgetWithText(CkButton, 'Reintentar'));
      await reveal(tester, boton);
      await tester.tap(boton);
      await tester.pumpAndSettle();
      expect(catalogo.refreshes, 2);
    });
  });

  group('copy', () {
    testWidgets('Escuchar reads the next bus when one shows', (tester) async {
      conPermiso();
      bus9();
      await h.pump(tester);
      await tester.tap(find.bySemanticsLabel('Escuchar esta pantalla'));
      await tester.pumpAndSettle();
      expect(
        h.speaker.spoken.single,
        contains(
          'Tu próximo bus pasa en 9 minutos. Ruta B12 hacia Portal Norte, '
          'desde AV. Chile.',
        ),
      );
    });

    testWidgets('the wifi search uses the one location label', (tester) async {
      await h.pump(tester);
      expect(find.text('Buscar cerca de mí'), findsNothing);
      expect(find.text('Usar mi ubicación'), findsNWidgets(2));
    });
  });
}
