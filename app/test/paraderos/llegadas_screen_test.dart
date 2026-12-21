import 'dart:async';

import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mirador/src/paraderos/geo.dart';
import 'package:mirador/src/paraderos/llegadas_api.dart';
import 'package:mirador/src/paraderos/llegadas_models.dart';
import 'package:mirador/src/paraderos/paraderos_feature.dart';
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

  Future<List<RutaSalidas>> porParada(String id) async => switch (id) {
    'troncal-07103' => [
      ruta('B28', 'Portal Norte', [a(15, 3), a(15, 8), a(15, 20)]),
    ],
    _ => const [],
  };

  Future<void> pumpResults(
    WidgetTester tester,
    Future<List<Llegada>> Function(String id) onFetch,
  ) async {
    api = FakeLlegadasApi(onFetch);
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
                llegadas: api,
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

  testWidgets('live minutes replace the timetable with «En vivo»', (
    tester,
  ) async {
    await pumpResults(tester, (id) async => [llegada('C15', 'Portal Suba', 9)]);
    expect(api.asked, ['troncal-07103']);
    expect(tester.widget<Text>(minutos()).data, '9');
    expect(find.text('En vivo', skipOffstage: false), findsOneWidget);
    expect(find.text(salidasHorarioNote, skipOffstage: false), findsNothing);
  });

  testWidgets('a live failure leaves the timetable panel as today', (
    tester,
  ) async {
    await pumpResults(tester, (id) async => throw const LlegadasUnavailable());
    expect(api.asked, ['troncal-07103']);
    expect(tester.widget<Text>(minutos()).data, '8');
    expect(find.text(salidasHorarioNote, skipOffstage: false), findsOneWidget);
    expect(find.text('En vivo', skipOffstage: false), findsNothing);
    expect(find.text('Reintentar', skipOffstage: false), findsNothing);
  });

  testWidgets('an empty live answer leaves the timetable panel as today', (
    tester,
  ) async {
    await pumpResults(tester, (id) async => const []);
    expect(tester.widget<Text>(minutos()).data, '8');
    expect(find.text(salidasHorarioNote, skipOffstage: false), findsOneWidget);
    expect(find.text('En vivo', skipOffstage: false), findsNothing);
  });

  testWidgets('asks every 30 s in the foreground and stops in the background', (
    tester,
  ) async {
    await pumpResults(tester, (id) async => [llegada('C15', 'Portal Suba', 9)]);
    await tester.pump(llegadasCada);
    expect(api.asked, hasLength(2));
    for (final s in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(s);
    }
    await tester.pump();
    await tester.pump(llegadasCada * 4);
    expect(api.asked, hasLength(2));
    for (final s in [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(s);
    }
    await tester.pump();
    expect(api.asked, hasLength(3));
  });

  testWidgets('leaving the Moverme tab stops the asking', (tester) async {
    await pumpResults(tester, (id) async => [llegada('C15', 'Portal Suba', 9)]);
    await tester.tap(find.byKey(const ValueKey('tab-Hoy')));
    await tester.pumpAndSettle();
    final antes = api.asked.length;
    await tester.pump(llegadasCada * 4);
    expect(api.asked, hasLength(antes));
  });

  testWidgets('a page over the screen stops the asking until it closes', (
    tester,
  ) async {
    await pumpResults(tester, (id) async => [llegada('C15', 'Portal Suba', 9)]);
    final navigator = tester.state<NavigatorState>(
      find.byType(Navigator).first,
    );
    unawaited(
      navigator.push(MaterialPageRoute<void>(builder: (_) => const Scaffold())),
    );
    await tester.pumpAndSettle();
    final antes = api.asked.length;
    await tester.pump(llegadasCada * 4);
    expect(api.asked, hasLength(antes));
    navigator.pop();
    await tester.pumpAndSettle();
    expect(api.asked, hasLength(antes + 1));
  });
}
