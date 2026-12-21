import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mirador/src/hoy/hoy_apis.dart';
import 'package:mirador/src/hoy/hoy_copy.dart';
import 'package:mirador/src/hoy/stored_catalog.dart';
import 'package:mirador/src/hoy/wifi.dart';
import 'package:mirador/src/paraderos/paraderos_cubit.dart';
import 'package:mirador/src/paraderos/paraderos_feature.dart';
import 'package:mirador/src/paraderos/salidas_models.dart';
import 'package:mirador/src/quejas/mis_quejas.dart';
import 'package:mirador/src/settings/settings.dart';
import 'package:mirador/src/settings/settings_cubit.dart';
import 'package:mirador/src/settings/settings_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../medicinas/fixtures.dart' show MemoryRecordatoriosStore;
import '../mercado/fake_mercado_api.dart';
import '../paraderos/fakes.dart';
import '../paraderos/salidas_fakes.dart';
import '../quejas/mis_quejas_fakes.dart';
import '../shell/fakes.dart';
import '../support/mirador_test_app.dart';
import 'dinero_fixtures.dart';
import 'fakes.dart';

final reloj = DateTime.utc(2026, 10, 1, 17);

class HoyHarness {
  HoyHarness({
    this.aire,
    this.wifi,
    this.pico,
    this.store,
    this.location,
    this.salidas,
    this.quejas = const [],
    this.mercado,
    this.dinero,
    this.ultima,
    this.paraderos,
  });

  FakeAireApi? aire;
  FakeWifiCatalog? wifi;
  FakePicoYPlacaApi? pico;
  MemoryPicoYPlacaStore? store;
  FakeDeviceLocation? location;
  FakeSalidasApi? salidas;
  List<QuejaEnviada> quejas;
  FakeMercadoApi? mercado;
  FakeDineroCatalog? dinero;
  MemoryUltimaParadaStore? ultima;
  FakeParaderosCatalog? paraderos;
  DateTime ahora = reloj;
  FakeSpeaker speaker = FakeSpeaker();
  List<Uri> abiertas = [];
  bool abre = true;
  late SettingsCubit settings;

  Future<void> pump(
    WidgetTester tester, {
    Set<Movilidad>? movilidad = const {Movilidad.bus},
    Map<String, Object> saved = const {},
    Size size = const Size(720, 3200),
    Catalog<WifiIndex>? wifiCatalog,
    AireApi? aireApi,
    PicoYPlacaApi? picoApi,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues(saved);
    settings = SettingsCubit(
      SettingsStore(await SharedPreferences.getInstance()),
    );
    await settings.load();
    location ??= FakeDeviceLocation(position: avChile);
    final catalogo =
        paraderos ?? FakeParaderosCatalog(index: await sampleIndex());
    final features = fakeFeatures(
      aire: aireApi ?? aire ?? FakeAireApi(),
      wifi: wifiCatalog ?? wifi ?? FakeWifiCatalog(index: wifiDeEjemplo()),
      picoYPlaca: picoApi ?? pico ?? FakePicoYPlacaApi(),
      picoYPlacaStore: store ??= MemoryPicoYPlacaStore(),
      location: location,
      enviadas: MemoryMisQuejasStore(quejas),
      recordatorios: MemoryRecordatoriosStore(),
      mercado: mercado,
      dinero: dinero,
      now: () => ahora,
    );
    await tester.pumpWidget(
      miradorTestApp(
        settings: settings,
        speaker: speaker,
        movilidad: movilidad,
        features: [
          for (final f in features)
            if (f is ParaderosFeature)
              ParaderosFeature(
                catalog: catalogo,
                location: location!,
                salidas: salidas,
                now: () => ahora,
                ultima: ultima,
              )
            else
              f,
        ],
        openUrl: (url) async {
          abiertas.add(url);
          return abre;
        },
        location: location,
      ),
    );
    await tester.pumpAndSettle();
  }
}

RutaSalidas rutaEn(String ruta, String hacia, int minutos) => RutaSalidas(
  ruta: ruta,
  hacia: hacia,
  salidas: [reloj.add(Duration(minutes: minutos))],
);

Finder pantallaHoy() => find.byKey(const ValueKey('screen-hoy'));

Finder scrollable() => find
    .descendant(
      of: pantallaHoy(),
      matching: find.byWidgetPredicate(
        (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
      ),
    )
    .first;

Future<void> reveal(WidgetTester tester, Finder target) async {
  tester.state<ScrollableState>(scrollable()).position.jumpTo(0);
  await tester.pump();
  await tester.scrollUntilVisible(target, 200, scrollable: scrollable());
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
}

Future<void> tapText(WidgetTester tester, String label) async {
  await reveal(tester, find.text(label));
  await tester.tap(find.text(label));
  await tester.pumpAndSettle();
}

Finder buscarWifi() => find.descendant(
  of: find.byKey(const ValueKey('hoy-wifi')),
  matching: find.text(wifiBuscar),
);

Future<void> tapWifi(WidgetTester tester) async {
  await reveal(tester, buscarWifi());
  await tester.tap(buscarWifi());
  await tester.pumpAndSettle();
}

Future<void> loadFonts(WidgetTester tester) => tester.runAsync(() async {
  final loader = FontLoader('Geist');
  for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
    final bytes = File('assets/fonts/Geist-$weight.ttf').readAsBytesSync();
    loader.addFont(Future.value(ByteData.sublistView(bytes)));
  }
  await loader.load();
});

Future<void> ubicarParadero(WidgetTester tester) async {
  final cubit = tester.element(pantallaHoy()).read<ParaderosCubit>();
  await tester.runAsync(() async {
    await cubit.ensureLoaded();
    await cubit.useMyLocation();
    await Future<void>.delayed(const Duration(milliseconds: 50));
  });
  await tester.pump();
}
