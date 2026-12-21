import 'dart:async';

import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mirador/src/paraderos/geo.dart';
import 'package:mirador/src/paraderos/llegadas_api.dart';
import 'package:mirador/src/paraderos/llegadas_models.dart';
import 'package:mirador/src/paraderos/paraderos_cubit.dart';
import 'package:mirador/src/paraderos/paraderos_feature.dart';
import 'package:mirador/src/paraderos/paraderos_state.dart';
import 'package:mirador/src/paraderos/salidas_models.dart';
import 'package:mirador/src/settings/settings_cubit.dart';
import 'package:mirador/src/settings/settings_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../shell/fakes.dart';
import '../support/mirador_test_app.dart';
import 'fakes.dart';
import 'llegadas_fakes.dart';
import 'salidas_fakes.dart';

void main() {
  late FakeLlegadasApi api;

  Future<List<Llegada>> una(String id) async => [
    llegada('C15', 'Portal Suba', 9),
  ];

  group('the cubit keeps one 30 s cadence', () {
    Future<ParaderosCubit> showResults(
      WidgetTester tester,
      Future<List<Llegada>> Function(String id) onFetch,
    ) async {
      api = FakeLlegadasApi(onFetch);
      final cubit = ParaderosCubit(
        FakeParaderosCatalog(index: await sampleIndex()),
        FakeDeviceLocation(),
        llegadas: api,
        now: () => ahora,
      );
      addTearDown(cubit.close);
      await cubit.ensureLoaded();
      await cubit.useMyLocation();
      await tester.pump();
      return cubit;
    }

    testWidgets('a resume asks once and then every 30 s, never twice', (
      tester,
    ) async {
      final cubit = await showResults(tester, una);
      cubit.verEnVivo();
      await tester.pump();
      await tester.pump(llegadasCada);
      expect(api.asked, hasLength(2));
      cubit.pausarEnVivo();
      await tester.pump(const Duration(minutes: 5));
      expect(api.asked, hasLength(2));
      cubit
        ..verEnVivo()
        ..verEnVivo()
        ..verEnVivo();
      await tester.pump();
      expect(api.asked, hasLength(3));
      await tester.pump(const Duration(seconds: 29));
      expect(api.asked, hasLength(3));
      await tester.pump(const Duration(seconds: 1));
      expect(api.asked, hasLength(4));
      await tester.pump(llegadasCada * 10);
      expect(api.asked, hasLength(14));
      cubit.pausarEnVivo();
    });

    testWidgets('a stop change keeps one cadence, only for the new stop', (
      tester,
    ) async {
      final cubit = await showResults(tester, una);
      cubit.verEnVivo();
      await tester.pump();
      await tester.pump(const Duration(seconds: 20));
      final portal = cubit.index!.paraderos.firstWhere(
        (p) => p.id == 'troncal-02000',
      );
      await cubit.pickStation(portal);
      await tester.pump();
      final nueva = cubit.state.results.first.paradero.id;
      expect(api.asked, ['troncal-07103', nueva]);
      await tester.pump(const Duration(seconds: 29));
      expect(api.asked, hasLength(2));
      await tester.pump(const Duration(seconds: 1));
      expect(api.asked, hasLength(3));
      await tester.pump(llegadasCada * 5);
      expect(api.asked, hasLength(8));
      expect(api.asked.skip(1), everyElement(nueva));
      cubit.pausarEnVivo();
    });

    testWidgets('an answer that lands while paused is dropped', (tester) async {
      final tarde = Completer<List<Llegada>>();
      final cubit = await showResults(tester, (id) => tarde.future);
      final estados = <ParaderosState>[];
      final sub = cubit.stream.listen(estados.add);
      addTearDown(sub.cancel);
      cubit.verEnVivo();
      await tester.pump();
      cubit.pausarEnVivo();
      tarde.complete([llegada('C15', 'Portal Suba', 4)]);
      await tester.pump();
      expect(cubit.state.enVivo, isNull);
      expect(estados.where((s) => s.enVivo != null), isEmpty);
      await tester.pump(llegadasCada * 4);
      expect(api.asked, hasLength(1));
    });

    testWidgets('a resume with a request still out does not ask twice', (
      tester,
    ) async {
      final tarde = Completer<List<Llegada>>();
      final cubit = await showResults(tester, (id) => tarde.future);
      cubit.verEnVivo();
      await tester.pump();
      cubit
        ..pausarEnVivo()
        ..verEnVivo();
      await tester.pump();
      expect(api.asked, hasLength(1));
      tarde.complete([llegada('C15', 'Portal Suba', 4)]);
      await tester.pump();
      expect(cubit.state.proximoEnVivo?.llegada.minutos, 4);
      cubit.pausarEnVivo();
    });

    testWidgets('a request that never answers is not asked again', (
      tester,
    ) async {
      final nunca = Completer<List<Llegada>>();
      final cubit = await showResults(tester, (id) => nunca.future);
      cubit.verEnVivo();
      await tester.pump();
      await tester.pump(llegadasCada * 5);
      expect(api.asked, hasLength(1));
      cubit.pausarEnVivo();
      nunca.complete(const []);
      await tester.pump();
    });

    for (final (nombre, salir) in <(String, void Function(ParaderosCubit))>[
      ('typing', (c) => c.chooseTyping()),
      ('reset', (c) => c.reset()),
    ]) {
      testWidgets('leaving the results ($nombre) stops the asking', (
        tester,
      ) async {
        final cubit = await showResults(tester, una);
        cubit.verEnVivo();
        await tester.pump();
        expect(cubit.state.enVivo, isNotNull);
        salir(cubit);
        expect(cubit.state.enVivo, isNull);
        await tester.pump(llegadasCada * 4);
        expect(api.asked, hasLength(1));
        await cubit.useMyLocation();
        await tester.pump();
        expect(api.asked, hasLength(2));
        await tester.pump(llegadasCada);
        expect(api.asked, hasLength(3));
        cubit.pausarEnVivo();
      });
    }
  });

  group('the screen', () {
    Future<List<RutaSalidas>> porParada(String id) async => switch (id) {
      'troncal-07103' => [
        ruta('B28', 'Portal Norte', [a(15, 3), a(15, 8), a(15, 20)]),
      ],
      _ => const [],
    };

    Future<void> pumpResults(
      WidgetTester tester,
      Future<List<Llegada>> Function(String id)? onFetch,
    ) async {
      api = FakeLlegadasApi(onFetch ?? (id) async => const []);
      SharedPreferences.setMockInitialValues({});
      final settings = SettingsCubit(
        SettingsStore(await SharedPreferences.getInstance()),
      );
      await settings.load();
      final location = FakeDeviceLocation(
        position: GeoPoint(avChile.latitude + 0.0036, avChile.longitude),
      );
      final catalog = FakeParaderosCatalog(index: await sampleIndex());
      await tester.pumpWidget(
        miradorTestApp(
          settings: settings,
          speaker: FakeSpeaker(),
          features: [
            for (final feature in fakeFeatures(
              paraderos: catalog,
              location: location,
            ))
              if (feature is ParaderosFeature)
                ParaderosFeature(
                  catalog: catalog,
                  location: location,
                  salidas: FakeSalidasApi(porParada),
                  llegadas: onFetch == null ? null : api,
                  now: () => ahora,
                  tileProvider: FakeTileProvider(),
                )
              else
                feature,
          ],
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('tab-Moverme')));
      await tester.pumpAndSettle();
      final button = find.widgetWithText(CkButton, 'Usar mi ubicación');
      await tester.ensureVisible(button);
      await tester.pumpAndSettle();
      await tester.tap(button);
      await tester.pumpAndSettle();
    }

    Finder minutos() =>
        find.byKey(const ValueKey('proximo-minutos'), skipOffstage: false);

    List<String> textos() => [
      for (final e in find.byType(RichText, skipOffstage: false).evaluate())
        (e.widget as RichText).text.toPlainText(),
    ];

    List<String> etiquetas() => [
      for (final e in find.byType(Semantics, skipOffstage: false).evaluate())
        if ((e.widget as Semantics).properties.label case final String l) l,
    ];

    void ciclo(WidgetTester tester, List<AppLifecycleState> estados) {
      for (final s in estados) {
        tester.binding.handleAppLifecycleStateChanged(s);
      }
    }

    const alFondo = [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ];
    const alFrente = [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ];

    testWidgets('returning to Moverme resumes the asking with one cadence', (
      tester,
    ) async {
      await pumpResults(tester, una);
      await tester.tap(find.byKey(const ValueKey('tab-Hoy')));
      await tester.pumpAndSettle();
      final fuera = api.asked.length;
      await tester.pump(llegadasCada * 4);
      expect(api.asked, hasLength(fuera));
      await tester.tap(find.byKey(const ValueKey('tab-Moverme')));
      await tester.pumpAndSettle();
      expect(api.asked, hasLength(fuera + 1));
      expect(tester.widget<Text>(minutos()).data, '9');
      await tester.pump(const Duration(seconds: 29));
      expect(api.asked, hasLength(fuera + 1));
      await tester.pump(const Duration(seconds: 1));
      expect(api.asked, hasLength(fuera + 2));
      await tester.pump(llegadasCada * 3);
      expect(api.asked, hasLength(fuera + 5));
      expect(api.asked.toSet(), {'troncal-07103'});
    });

    testWidgets('a resume shows the timetable until the new answer, then one '
        'cadence', (tester) async {
      Completer<List<Llegada>>? retenida;
      await pumpResults(tester, (id) => retenida?.future ?? una(id));
      expect(tester.widget<Text>(minutos()).data, '9');
      ciclo(tester, alFondo);
      await tester.pump(const Duration(minutes: 2));
      expect(api.asked, hasLength(1));
      retenida = Completer<List<Llegada>>();
      ciclo(tester, alFrente);
      await tester.pump();
      expect(api.asked, hasLength(2));
      expect(find.text('En vivo', skipOffstage: false), findsNothing);
      expect(tester.widget<Text>(minutos()).data, '8');
      expect(
        find.text(salidasHorarioNote, skipOffstage: false),
        findsOneWidget,
      );
      retenida.complete([llegada('C15', 'Portal Suba', 7)]);
      retenida = null;
      await tester.pump();
      expect(tester.widget<Text>(minutos()).data, '7');
      expect(find.text('En vivo', skipOffstage: false), findsOneWidget);
      await tester.pump(const Duration(seconds: 29));
      expect(api.asked, hasLength(2));
      await tester.pump(const Duration(seconds: 1));
      expect(api.asked, hasLength(3));
      await tester.pump(llegadasCada * 4);
      expect(api.asked, hasLength(7));
    });

    testWidgets('a background on another tab asks nothing', (tester) async {
      await pumpResults(tester, una);
      await tester.tap(find.byKey(const ValueKey('tab-Hoy')));
      await tester.pumpAndSettle();
      final fuera = api.asked.length;
      ciclo(tester, alFondo);
      await tester.pump(llegadasCada * 2);
      ciclo(tester, alFrente);
      await tester.pump();
      await tester.pump(llegadasCada * 2);
      expect(api.asked, hasLength(fuera));
      await tester.tap(find.byKey(const ValueKey('tab-Moverme')));
      await tester.pumpAndSettle();
      expect(api.asked, hasLength(fuera + 1));
      await tester.pump(llegadasCada);
      expect(api.asked, hasLength(fuera + 2));
    });

    testWidgets('a background under a covering page asks nothing until the '
        'page closes', (tester) async {
      await pumpResults(tester, una);
      final navigator = tester.state<NavigatorState>(
        find.byType(Navigator).first,
      );
      unawaited(
        navigator.push(
          MaterialPageRoute<void>(builder: (_) => const Scaffold()),
        ),
      );
      await tester.pumpAndSettle();
      final antes = api.asked.length;
      ciclo(tester, alFondo);
      await tester.pump(llegadasCada * 2);
      ciclo(tester, alFrente);
      await tester.pump();
      await tester.pump(llegadasCada * 2);
      expect(api.asked, hasLength(antes));
      navigator.pop();
      await tester.pumpAndSettle();
      expect(api.asked, hasLength(antes + 1));
      await tester.pump(llegadasCada);
      expect(api.asked, hasLength(antes + 2));
    });

    testWidgets('every live failure shows exactly the screen without live '
        'arrivals', (tester) async {
      await pumpResults(tester, null);
      expect(api.asked, isEmpty);
      final sinVivo = (textos(), etiquetas());
      expect(sinVivo.$1, contains(salidasHorarioNote));
      for (final falla in <Future<List<Llegada>> Function(String)>[
        (id) async => throw const LlegadasUnavailable(),
        (id) async => throw const LlegadasOffline(),
        (id) async => throw StateError('otro'),
        (id) async => const [],
      ]) {
        await tester.pumpWidget(const SizedBox());
        await tester.pump();
        await pumpResults(tester, falla);
        expect(api.asked, ['troncal-07103']);
        expect(textos(), sinVivo.$1);
        expect(etiquetas(), sinVivo.$2);
        await tester.pump(llegadasCada);
        expect(textos(), sinVivo.$1);
        expect(etiquetas(), sinVivo.$2);
        expect(tester.takeException(), isNull);
      }
    });
  });
}
