import 'dart:async';

import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mirador/src/paraderos/geo.dart';
import 'package:mirador/src/paraderos/paraderos_feature.dart';
import 'package:mirador/src/paraderos/salidas_api.dart';
import 'package:mirador/src/paraderos/salidas_models.dart';
import 'package:mirador/src/settings/settings_cubit.dart';
import 'package:mirador/src/settings/settings_store.dart';
import 'package:mirador/src/ui/horario_tag.dart';
import 'package:mirador/src/ui/mirador_tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../shell/fakes.dart';
import '../support/mirador_test_app.dart';
import 'fakes.dart';
import 'salidas_fakes.dart';

void main() {
  var reloj = ahora;

  Future<void> pumpResults(
    WidgetTester tester,
    Future<List<RutaSalidas>> Function(String id) onFetch, {
    bool settle = true,
  }) async {
    reloj = ahora;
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
                salidas: FakeSalidasApi(onFetch),
                now: () => reloj,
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
    settle ? await tester.pumpAndSettle() : await tester.pump();
  }

  Future<void> reveal(WidgetTester tester, Finder target) async {
    final scrollable = find
        .descendant(
          of: find.byKey(const ValueKey('screen-moverme')),
          matching: find.byType(Scrollable),
        )
        .first;
    tester.state<ScrollableState>(scrollable).position.jumpTo(0);
    await tester.pump();
    await tester.scrollUntilVisible(target, 200, scrollable: scrollable);
  }

  Future<List<RutaSalidas>> porParada(String id) async => switch (id) {
    'troncal-07103' => [
      ruta('B28', 'Portal Norte', [a(15, 3), a(15, 8), a(15, 20)]),
    ],
    'zonal-100A01' => [
      ruta('G11', 'Usme', [a(15, 12)]),
    ],
    _ => const [],
  };

  testWidgets('the big minutes are for the first bus reachable on foot', (
    tester,
  ) async {
    await pumpResults(tester, porParada);
    final minutos = find.byKey(const ValueKey('proximo-minutos'));
    await reveal(tester, minutos);
    expect(tester.widget<Text>(minutos).data, '8');
    expect(find.text('Tú, AV. Chile'), findsOneWidget);
    expect(find.byKey(const ValueKey('chip-B28-Portal Norte')), findsOneWidget);
    expect(find.byKey(const ValueKey('chip-G11-Usme')), findsOneWidget);
  });

  testWidgets('the leave time comes from the walking time of the stop', (
    tester,
  ) async {
    await pumpResults(tester, porParada);
    await reveal(tester, find.text('AV. Chile'));
    final detail = find.descendant(
      of: find.ancestor(
        of: find.text('AV. Chile', skipOffstage: false),
        matching: find.byType(Column),
      ),
      matching: find.textContaining('min a pie', skipOffstage: false),
    );
    final walk = RegExp(
      r'^(\d+) min a pie',
    ).firstMatch(tester.widget<Text>(detail.first).data!);
    expect(walk, isNotNull);
    final salida = a(
      15,
      8,
    ).subtract(Duration(minutes: int.parse(walk!.group(1)!)));
    expect(
      find.textContaining(
        'Sal a las ${horaCorta(salida)}',
        findRichText: true,
        skipOffstage: false,
      ),
      findsOneWidget,
    );
  });

  testWidgets('rows list only the reachable times, per route with "hacia"', (
    tester,
  ) async {
    await pumpResults(tester, porParada);
    final times = find.text('3:08\u00A0p.\u00A0m. · 3:20\u00A0p.\u00A0m.');
    await reveal(tester, times);
    expect(times, findsOneWidget);
    expect(find.text('B28 hacia Portal Norte'), findsWidgets);
    expect(find.text('G11 hacia Usme'), findsWidgets);
    expect(
      find.text('3:03\u00A0p.\u00A0m.', skipOffstage: false),
      findsNothing,
    );
  });

  testWidgets('times are ink with the Horario tag and the not-live copy', (
    tester,
  ) async {
    await pumpResults(tester, porParada);
    final hora = find.byKey(const ValueKey('proximo-minutos'));
    await reveal(tester, hora);
    final context = tester.element(hora);
    expect(tester.widget<Text>(hora).style?.color, context.ck.textPrimary);
    expect(find.byType(HorarioTag), findsWidgets);
    expect(find.text('Horario'), findsWidgets);
    expect(
      find.text('Son horarios, no tiempos en vivo.', skipOffstage: false),
      findsOneWidget,
    );
    final times = find.text('3:08\u00A0p.\u00A0m. · 3:20\u00A0p.\u00A0m.');
    await reveal(tester, times);
    final color = tester.widget<Text>(times).style?.color;
    expect(color, context.ck.textPrimary);
    expect(
      tester
          .widgetList<HorarioTag>(find.byType(HorarioTag, skipOffstage: false))
          .where((t) => t.onCard),
      isNotEmpty,
    );
    expect(color, isNot(context.mirador.statusGreen));
  });

  testWidgets('a stop with no scheduled buses says so instead of nothing', (
    tester,
  ) async {
    await pumpResults(tester, (id) async => const []);
    final aviso = find.text(
      'No hay buses programados en la próxima hora y media.',
      skipOffstage: false,
    );
    expect(aviso, findsWidgets);
    await reveal(tester, aviso.first);
    final etiquetas = [
      for (final w in tester.widgetList<Semantics>(
        find.byType(Semantics, skipOffstage: false),
      ))
        w.properties.label ?? '',
    ];
    expect(
      etiquetas.where(
        (l) =>
            l.contains('AV. Chile') &&
            l.endsWith('No hay buses programados en la próxima hora y media.'),
      ),
      isNotEmpty,
    );
    expect(find.byType(HorarioTag), findsNothing);
  });

  testWidgets('a 503 keeps the stops, says so and Reintentar recovers', (
    tester,
  ) async {
    var falla = true;
    await pumpResults(tester, (id) async {
      if (falla) throw const SalidasUnavailable();
      return porParada(id);
    });
    expect(
      find.text('No pudimos consultar los horarios. Intenta en un momento.'),
      findsOneWidget,
    );
    await reveal(tester, find.text('AV. Chile'));
    expect(find.textContaining('min a pie'), findsWidgets);
    expect(find.byKey(const ValueKey('proximo-minutos')), findsNothing);
    falla = false;
    final retry = find.widgetWithText(CkButton, 'Reintentar');
    await reveal(tester, retry);
    await tester.tap(retry);
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('proximo-minutos'), skipOffstage: false),
      findsOneWidget,
    );
  });

  testWidgets('a skeleton while loading, then the offline message', (
    tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final respuesta = Completer<List<RutaSalidas>>();
    await pumpResults(tester, (_) => respuesta.future, settle: false);
    await tester.pump();
    expect(find.byType(CkSkeletonGroup), findsOneWidget);
    respuesta.completeError(const SalidasOffline());
    await tester.pumpAndSettle();
    expect(find.byType(CkSkeletonGroup), findsNothing);
    expect(
      find.text('Sin conexión. No pudimos consultar los horarios.'),
      findsOneWidget,
    );
    expect(find.widgetWithText(CkButton, 'Reintentar'), findsOneWidget);
  });

  void tall(WidgetTester tester) {
    tester.view.physicalSize = const Size(800, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  testWidgets('the next bus shows above the map', (tester) async {
    tall(tester);
    await pumpResults(tester, porParada);
    final minutos = find.byKey(const ValueKey('proximo-minutos'));
    expect(
      tester.getTopLeft(minutos).dy,
      lessThan(tester.getTopLeft(find.byType(FlutterMap)).dy),
    );
  });

  testWidgets('the minutes count down every 30 seconds', (tester) async {
    await pumpResults(tester, porParada);
    final minutos = find.byKey(const ValueKey('proximo-minutos'));
    expect(tester.widget<Text>(minutos).data, '8');
    reloj = ahora.add(const Duration(minutes: 1));
    await tester.pump(const Duration(seconds: 30));
    expect(tester.widget<Text>(minutos).data, '7');
    reloj = ahora.add(const Duration(minutes: 2));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(tester.widget<Text>(minutos).data, '6');
  });

  testWidgets('back in the foreground after two hours it asks again', (
    tester,
  ) async {
    var pedidas = 0;
    await pumpResults(tester, (id) async {
      pedidas++;
      return id == 'troncal-07103'
          ? [
              ruta('B28', 'Portal Norte', [
                reloj.add(const Duration(minutes: 8)),
              ]),
            ]
          : const [];
    });
    final minutos = find.byKey(const ValueKey('proximo-minutos'));
    expect(tester.widget<Text>(minutos).data, '8');
    final primeras = pedidas;
    reloj = ahora.add(const Duration(hours: 2));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(pedidas, primeras * 2);
    expect(tester.widget<Text>(minutos).data, '8');
  });

  testWidgets('the origin card asks where you leave from', (tester) async {
    tall(tester);
    await pumpResults(tester, porParada);
    expect(
      find.text('¿Desde dónde sales?', skipOffstage: false),
      findsOneWidget,
    );
    expect(find.text('¿A dónde vas?', skipOffstage: false), findsNothing);
  });
}
