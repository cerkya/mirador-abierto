import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mirador/src/hoy/hoy_copy.dart';
import 'package:mirador/src/paraderos/device_location.dart';
import 'package:mirador/src/paraderos/geo.dart';
import 'package:mirador/src/settings/municipio.dart';
import 'package:mirador/src/settings/municipio_copy.dart';
import 'package:mirador/src/settings/settings_cubit.dart';
import 'package:mirador/src/settings/settings_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../paraderos/fakes.dart' show FakeDeviceLocation;
import '../shell/fakes.dart';
import '../support/mirador_test_app.dart';

void main() {
  late FakeDeviceLocation location;
  late SettingsCubit settings;

  Future<void> openPicker(WidgetTester tester) async {
    tester.view.physicalSize = const Size(720, 1600);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    settings = SettingsCubit(
      SettingsStore(await SharedPreferences.getInstance()),
    );
    await settings.load();
    await tester.pumpWidget(
      miradorTestApp(
        settings: settings,
        speaker: FakeSpeaker(),
        location: location,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Ajustes'));
    await tester.pumpAndSettle();
    expect(find.text(municipioTitle), findsOneWidget);
    expect(find.text('Bogotá, D.C.'), findsOneWidget);
    await tester.tap(find.text(municipioTitle));
    await tester.pumpAndSettle();
  }

  Future<List<String>?> saved() async => (await SharedPreferences.getInstance())
      .getStringList('mirador.municipio');

  setUp(() => location = FakeDeviceLocation());

  testWidgets('finds a town without accents and keeps the choice', (
    tester,
  ) async {
    await openPicker(tester);
    expect(find.text(municipioAyuda), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'CUCUTA');
    await tester.pumpAndSettle();
    await tester.tap(find.text('San José de Cúcuta, Norte de Santander'));
    await tester.pumpAndSettle();
    expect(find.text(municipioTitle), findsOneWidget);
    expect(find.text('San José de Cúcuta, Norte de Santander'), findsOneWidget);
    expect(settings.state.municipio.codigo, '54001');
    expect(await saved(), [
      '54001',
      'San José de Cúcuta',
      'Norte de Santander',
      'Cúcuta',
    ]);
    expect(location.requests, 0);
  });

  testWidgets('says so when no town has that name', (tester) async {
    await openPicker(tester);
    await tester.enterText(find.byType(TextField), 'Zzzz');
    await tester.pumpAndSettle();
    expect(find.text(municipioSinResultados('Zzzz')), findsOneWidget);
  });

  testWidgets('Usar mi ubicación picks the nearest town', (tester) async {
    location.position = const GeoPoint(6.2499, -75.5683);
    await openPicker(tester);
    await tester.tap(find.text(municipioUbicacionBoton));
    await tester.pumpAndSettle();
    expect(location.requests, 1);
    expect(settings.state.municipio.codigo, '05001');
    expect(
      find.text(municipioUbicadoMessage('Medellín, Antioquia')),
      findsOneWidget,
    );
    expect((await saved())!.first, '05001');
  });

  testWidgets('a denied location explains it and keeps the town', (
    tester,
  ) async {
    location.access = LocationAccess.denied;
    await openPicker(tester);
    await tester.tap(find.text(municipioUbicacionBoton));
    await tester.pumpAndSettle();
    expect(
      find.text(ubicacionMensaje(UbicacionProblema.denegada)),
      findsOneWidget,
    );
    expect(settings.state.municipioElegido, isNull);
    expect(await saved(), isNull);
  });

  testWidgets('confirming the current town keeps it as the choice', (
    tester,
  ) async {
    await openPicker(tester);
    await tester.tap(find.text('Bogotá, D.C.'));
    await tester.pumpAndSettle();
    expect(settings.state.municipioElegido, Municipio.bogota);
    expect((await saved())!.first, '11001');
  });

  testWidgets('a location denied for good offers the phone settings', (
    tester,
  ) async {
    location.access = LocationAccess.deniedForever;
    await openPicker(tester);
    await tester.tap(find.text(municipioUbicacionBoton));
    await tester.pumpAndSettle();
    expect(
      find.text(ubicacionMensaje(UbicacionProblema.denegadaSiempre)),
      findsOneWidget,
    );
    await tester.tap(find.text(municipioAbrirAjustes));
    await tester.pumpAndSettle();
    expect(location.settingsOpened, 1);
    expect(await saved(), isNull);
  });

  testWidgets('no nearby row when the nearest is the town already shown', (
    tester,
  ) async {
    location.checked = LocationAccess.granted;
    await openPicker(tester);
    expect(find.text(municipioCercaTitle), findsNothing);
    expect(find.text('Bogotá, D.C.'), findsOneWidget);
    expect(location.requests, 0);
  });

  testWidgets('the town list ships as an app asset', (tester) async {
    final municipios = await tester.runAsync(
      () => AssetMunicipiosCatalog(rootBundle).cargar(),
    );
    expect(municipios!.porCodigo('11001'), Municipio.bogota);
  });
}
