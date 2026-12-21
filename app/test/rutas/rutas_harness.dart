import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mirador/src/lugares/sitio.dart';
import 'package:mirador/src/paraderos/device_location.dart';
import 'package:mirador/src/paraderos/paradero.dart';
import 'package:mirador/src/paraderos/paraderos_feature.dart';
import 'package:mirador/src/paraderos/salidas_models.dart';
import 'package:mirador/src/rutas/recientes_store.dart';
import 'package:mirador/src/settings/settings.dart';
import 'package:mirador/src/settings/settings_cubit.dart';
import 'package:mirador/src/settings/settings_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../paraderos/fakes.dart';
import '../paraderos/salidas_fakes.dart';
import '../shell/fakes.dart';
import '../support/mirador_test_app.dart';
import 'rutas_fakes.dart';
import 'rutas_json.dart';

class RutasHarness {
  RutasHarness({
    List<String> recientes = const [],
    this.conArchivo = true,
    this.conUbicacion = true,
    SitiosIndex? sitios,
    SitiosEstado estado = SitiosEstado.cargando,
  }) : recientes = MemoryRecientesRutasStore(recientes),
       sitios = ValueNotifier(sitios),
       estado = ValueNotifier(estado);

  final ValueNotifier<SitiosIndex?> sitios;
  final ValueNotifier<SitiosEstado> estado;

  final MemoryRecientesRutasStore recientes;
  final bool conArchivo;
  final bool conUbicacion;
  final api = FakeRutasApi();
  final speaker = FakeSpeaker();
  final ultima = MemoryUltimaParadaStore();
  DateTime reloj = utc(21, 0);
  late FakeDeviceLocation location;
  late FakeSalidasApi salidas;
  late SettingsCubit settings;
  late ParaderosIndex index;

  Paradero stop(String id) => index.paraderos.firstWhere((p) => p.id == id);

  Future<void> pump(
    WidgetTester tester, {
    Size size = const Size(360, 800),
    TextSize textSize = TextSize.normal,
    ThemeChoice theme = ThemeChoice.light,
    Set<Movilidad> movilidad = const {Movilidad.bus},
    List<RutaSalidas> Function(String id)? onSalidas,
  }) async {
    tester.view.physicalSize = size * 3;
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    settings = SettingsCubit(
      SettingsStore(await SharedPreferences.getInstance()),
    );
    await settings.load();
    await settings.setTextSize(textSize);
    await settings.setTheme(theme);
    index = await rutasIndex();
    location = FakeDeviceLocation(
      position: personaCalle72,
      checked: conUbicacion ? LocationAccess.granted : LocationAccess.denied,
    );
    salidas = FakeSalidasApi(
      (id) async => onSalidas == null ? const [] : onSalidas(id),
    );
    final catalog = FakeParaderosCatalog(index: conArchivo ? index : null);
    await tester.pumpWidget(
      miradorTestApp(
        settings: settings,
        speaker: speaker,
        movilidad: movilidad,
        location: location,
        features: [
          for (final f in fakeFeatures(
            paraderos: catalog,
            location: location,
            now: () => reloj,
          ))
            if (f is ParaderosFeature)
              ParaderosFeature(
                catalog: catalog,
                location: location,
                salidas: salidas,
                ultima: ultima,
                now: () => reloj,
                rutas: api,
                recientes: recientes,
                sitios: sitios,
                sitiosEstado: estado,
                tileProvider: FakeTileProvider(),
              )
            else
              f,
        ],
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> moverme(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey('tab-Moverme')));
    await tester.pumpAndSettle();
  }

  Future<void> mostrar(WidgetTester tester, Finder target) async {
    await Scrollable.ensureVisible(tester.element(target), alignment: 0.3);
    await tester.pumpAndSettle();
  }

  Future<void> abrirPlanner(WidgetTester tester) async {
    await moverme(tester);
    await mostrar(tester, find.byKey(const ValueKey('donde-vas-campo')));
    await tester.tap(find.byKey(const ValueKey('donde-vas-campo')));
    await tester.pumpAndSettle();
  }

  Future<void> escribir(WidgetTester tester, String texto) async {
    await tester.enterText(find.byType(TextField), texto);
    await tester.pumpAndSettle();
  }

  Future<void> elegir(WidgetTester tester, String id) async {
    final row = find.byKey(ValueKey('rutas-lugar-$id'));
    await mostrar(tester, row);
    await tester.tap(row);
    await tester.pumpAndSettle();
  }

  Future<void> reveal(WidgetTester tester, Finder target) async {
    await tester.scrollUntilVisible(
      target,
      200,
      scrollable: find
          .descendant(
            of: find.byKey(const ValueKey('screen-rutas')),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.pumpAndSettle();
  }
}
