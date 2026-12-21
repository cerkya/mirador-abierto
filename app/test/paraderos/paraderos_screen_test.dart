import 'dart:io';

import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mirador/src/paraderos/device_location.dart';
import 'package:mirador/src/paraderos/paraderos_catalog.dart';
import 'package:mirador/src/paraderos/paraderos_feature.dart';
import 'package:mirador/src/settings/settings_cubit.dart';
import 'package:mirador/src/settings/settings_store.dart';
import 'package:mirador/src/ui/mirador_card.dart';
import 'package:mirador/src/ui/mirador_tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../shell/fakes.dart';
import '../support/mirador_test_app.dart';
import 'fakes.dart';

void main() {
  late FakeDeviceLocation location;
  late FakeParaderosCatalog catalog;
  late FakeSpeaker speaker;

  Future<void> pumpMoverme(
    WidgetTester tester, {
    bool withIndex = true,
    Future<ParaderosRefresh> Function()? onRefresh,
    Map<String, Object> saved = const {},
  }) async {
    SharedPreferences.setMockInitialValues(saved);
    final settings = SettingsCubit(
      SettingsStore(await SharedPreferences.getInstance()),
    );
    await settings.load();
    speaker = FakeSpeaker();
    location = FakeDeviceLocation();
    catalog = FakeParaderosCatalog(
      index: withIndex ? await sampleIndex() : null,
      onRefresh: onRefresh,
    );
    await tester.pumpWidget(
      miradorTestApp(
        settings: settings,
        speaker: speaker,
        features: [
          for (final feature in fakeFeatures(
            paraderos: catalog,
            location: location,
          ))
            if (feature is ParaderosFeature)
              ParaderosFeature(
                catalog: catalog,
                location: location,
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

  Future<void> tapButton(WidgetTester tester, String label) async {
    final finder = find.widgetWithText(CkButton, label);
    await reveal(tester, finder);
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> listen(WidgetTester tester) async {
    await tester.tap(find.bySemanticsLabel('Escuchar esta pantalla'));
    await tester.pumpAndSettle();
  }

  testWidgets('the tab explains the ask and does not touch the location', (
    tester,
  ) async {
    await pumpMoverme(tester);
    expect(find.byKey(const ValueKey('screen-moverme')), findsOneWidget);
    expect(find.text('Paraderos cerca de ti'), findsOneWidget);
    expect(find.textContaining('se queda en tu celular'), findsOneWidget);
    expect(
      find.textContaining(
        'Para mostrarte buses y rutas enviamos el código del paradero, no tu '
        'ubicación.',
      ),
      findsOneWidget,
    );
    expect(find.widgetWithText(CkButton, 'Usar mi ubicación'), findsOneWidget);
    expect(find.text('Permitir ubicación'), findsNothing);
    expect(
      find.widgetWithText(CkButton, 'Escribir una estación'),
      findsOneWidget,
    );
    expect(location.requests, 0);
    expect(location.reads, 0);
    expect(catalog.refreshes, 1);
  });

  testWidgets('the app start and the other tabs never ask for location', (
    tester,
  ) async {
    await pumpMoverme(tester);
    for (final tab in ['Mercado', 'Revisar', 'Ajustes', 'Hoy']) {
      await tester.tap(find.byKey(ValueKey('tab-$tab')));
      await tester.pumpAndSettle();
    }
    expect(location.requests, 0);
  });

  testWidgets(
    'allowing location lists the nearest stops with distance and minutes',
    (tester) async {
      await pumpMoverme(tester);
      await tapButton(tester, 'Usar mi ubicación');
      expect(location.requests, 1);
      await reveal(tester, find.text('AV. Chile'));
      expect(find.text('Cerca de ti · el más cercano primero'), findsOneWidget);
      expect(find.text('AV. Chile'), findsOneWidget);
      expect(find.text('Cra. 30 – Calle 72'), findsOneWidget);
      expect(find.text('1 min a pie · 10 m'), findsOneWidget);
      final order = [
        'AV. Chile',
        'Cra. 30 – Calle 72',
        'Portal 80',
      ].map((t) => tester.getTopLeft(find.text(t)).dy).toList();
      expect([...order]..sort(), order);
      await reveal(tester, find.text('Instituto Nacional de Cancerología'));
      expect(
        find.textContaining('min a pie', skipOffstage: false),
        findsNWidgets(5),
      );
      await reveal(tester, find.textContaining('línea recta'));
      expect(find.textContaining('línea recta'), findsOneWidget);
      final source = find.textContaining(
        'Fuente: TRANSMILENIO S.A: www.transmilenio.gov.co',
      );
      await reveal(tester, source);
      expect(source, findsOneWidget);
    },
  );

  testWidgets('the idle card asks where to and shows no map yet', (
    tester,
  ) async {
    await pumpMoverme(tester);
    expect(find.text('Moverme'), findsWidgets);
    expect(
      find.descendant(
        of: find.byType(MiradorCard),
        matching: find.text('¿Desde dónde sales?'),
      ),
      findsOneWidget,
    );
    expect(find.byType(FlutterMap), findsNothing);
  });

  testWidgets('results draw the map with the person and every stop', (
    tester,
  ) async {
    await pumpMoverme(tester);
    await tapButton(tester, 'Usar mi ubicación');
    expect(find.byType(FlutterMap), findsOneWidget);
    final markers = tester.widget<MarkerLayer>(find.byType(MarkerLayer));
    expect(markers.markers, hasLength(6));
    expect(find.text('© OpenStreetMap contributors'), findsOneWidget);
    expect(
      find.bySemanticsLabel(
        RegExp('Mapa con tu ubicación y los paraderos cercanos'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('a typed station is the map centre, not the person', (
    tester,
  ) async {
    await pumpMoverme(tester);
    await tapButton(tester, 'Escribir una estación');
    await tester.enterText(find.byType(TextField), 'av chile');
    await tester.pump();
    await tapButton(tester, 'Buscar paraderos');
    expect(
      find.bySemanticsLabel(RegExp('Mapa de los paraderos cerca de AV. Chile')),
      findsOneWidget,
    );
  });

  testWidgets('rows show a TM or SITP pill, name and walking time', (
    tester,
  ) async {
    await pumpMoverme(tester);
    await tapButton(tester, 'Usar mi ubicación');
    await reveal(tester, find.text('Instituto Nacional de Cancerología'));
    expect(find.text('TM', skipOffstage: false), findsNWidgets(2));
    expect(find.text('SITP', skipOffstage: false), findsNWidgets(3));
    final tm = tester.widget<DecoratedBox>(
      find
          .ancestor(
            of: find.text('TM').first,
            matching: find.byType(DecoratedBox),
          )
          .first,
    );
    final context = tester.element(find.text('TM').first);
    expect((tm.decoration as BoxDecoration).color, context.mirador.routePill);
    expect(find.text('Horario'), findsNothing);
  });

  testWidgets(
    'denied shows the typed form and says only stations are searched',
    (tester) async {
      await pumpMoverme(tester);
      location.access = LocationAccess.denied;
      await tapButton(tester, 'Usar mi ubicación');
      expect(
        find.textContaining('No pudimos usar tu ubicación'),
        findsOneWidget,
      );
      expect(find.textContaining('estación de TransMilenio'), findsWidgets);
      expect(find.textContaining('no buscamos direcciones'), findsOneWidget);
      expect(find.widgetWithText(CkButton, 'Buscar paraderos'), findsOneWidget);
      expect(find.widgetWithText(CkButton, 'Abrir ajustes'), findsNothing);
      expect(
        find.widgetWithText(CkButton, 'Usar mi ubicación'),
        findsOneWidget,
      );
    },
  );

  testWidgets('permanently denied offers the phone settings', (tester) async {
    await pumpMoverme(tester);
    location.access = LocationAccess.deniedForever;
    await tapButton(tester, 'Usar mi ubicación');
    expect(find.textContaining('Ajustes del teléfono'), findsOneWidget);
    expect(find.widgetWithText(CkButton, 'Usar mi ubicación'), findsNothing);
    await tapButton(tester, 'Abrir ajustes');
    expect(location.settingsOpened, 1);
  });

  testWidgets('GPS off and no fix each explain themselves', (tester) async {
    await pumpMoverme(tester);
    location.access = LocationAccess.serviceOff;
    await tapButton(tester, 'Usar mi ubicación');
    expect(
      find.textContaining('El GPS de tu teléfono está apagado'),
      findsOneWidget,
    );
    location.access = LocationAccess.granted;
    location.position = null;
    await tapButton(tester, 'Usar mi ubicación');
    expect(find.textContaining('No pudimos saber dónde estás'), findsOneWidget);
  });

  testWidgets('typing a station name lists the stops near it', (tester) async {
    await pumpMoverme(tester);
    await tapButton(tester, 'Escribir una estación');
    expect(location.requests, 0);
    await tester.enterText(find.byType(TextField), 'av chile');
    await tester.pump();
    await tapButton(tester, 'Buscar paraderos');
    await reveal(tester, find.text('Cra. 30 – Calle 72'));
    expect(
      find.text('Cerca de AV. Chile · el más cercano primero'),
      findsOneWidget,
    );
    expect(find.text('Cra. 30 – Calle 72'), findsOneWidget);
    expect(location.requests, 0);
    expect(location.reads, 0);
  });

  testWidgets('the search button waits for some text', (tester) async {
    await pumpMoverme(tester);
    await tapButton(tester, 'Escribir una estación');
    final button = tester.widget<CkButton>(
      find.widgetWithText(CkButton, 'Buscar paraderos'),
    );
    expect(button.onPressed, isNull);
  });

  testWidgets('several matches ask which station', (tester) async {
    await pumpMoverme(tester);
    await tapButton(tester, 'Escribir una estación');
    await tester.enterText(find.byType(TextField), 'portal');
    await tester.pump();
    await tapButton(tester, 'Buscar paraderos');
    expect(find.text('¿Cuál estación? Escoge una'), findsOneWidget);
    await tester.tap(find.text('Portal Norte – Unicervantes'));
    await tester.pumpAndSettle();
    await reveal(tester, find.textContaining('Cerca de Portal Norte'));
    expect(find.textContaining('Cerca de Portal Norte'), findsOneWidget);
  });

  testWidgets('a name that matches nothing says so and lets the person retry', (
    tester,
  ) async {
    await pumpMoverme(tester);
    await tapButton(tester, 'Escribir una estación');
    await tester.enterText(find.byType(TextField), 'Calle 99');
    await tester.pump();
    await tapButton(tester, 'Buscar paraderos');
    expect(find.textContaining('No encontramos “Calle 99”'), findsOneWidget);
    await tapButton(tester, 'Buscar otra vez');
    expect(find.widgetWithText(CkButton, 'Buscar paraderos'), findsOneWidget);
  });

  testWidgets('offline with no saved list explains and retries', (
    tester,
  ) async {
    await pumpMoverme(
      tester,
      withIndex: false,
      onRefresh: () async => const ParaderosUnreachable(),
    );
    expect(find.textContaining('bajar la lista una vez'), findsOneWidget);
    expect(find.widgetWithText(CkButton, 'Usar mi ubicación'), findsNothing);
    catalog.onRefresh = () async {
      catalog.index = await sampleIndex();
      return ParaderosUpdated(catalog.index!);
    };
    await tapButton(tester, 'Intentar otra vez');
    expect(find.widgetWithText(CkButton, 'Usar mi ubicación'), findsOneWidget);
  });

  testWidgets('Escuchar reads the start, the results and the typed form', (
    tester,
  ) async {
    await pumpMoverme(tester);
    await listen(tester);
    expect(speaker.spoken.last, startsWith('Paraderos cerca de ti.'));
    expect(
      speaker.spoken.last,
      contains('Tu ubicación se queda en tu celular'),
    );
    await tester.tap(find.text('Parar'));
    await tester.pumpAndSettle();
    await tapButton(tester, 'Usar mi ubicación');
    await listen(tester);
    final spoken = speaker.spoken.last;
    expect(
      spoken,
      startsWith('Paraderos cerca de ti. El más cercano primero.'),
    );
    expect(
      spoken,
      contains('1. AV. Chile, troncal, a 1 minuto caminando, 10 metros.'),
    );
    expect(
      spoken,
      contains('2. Cra. 30 – Calle 72, zonal, a 1 minuto caminando'),
    );
    expect(RegExp(r'\d\. ').allMatches(spoken), hasLength(5));
    await tester.tap(find.text('Parar'));
    await tester.pumpAndSettle();
    location.access = LocationAccess.denied;
    await tapButton(tester, 'Usar mi ubicación');
    await listen(tester);
    expect(speaker.spoken.last, contains('No pudimos usar tu ubicación'));
  });

  testWidgets('with auto read-aloud on, opening Moverme reads it', (
    tester,
  ) async {
    await pumpMoverme(tester, saved: {'mirador.auto_read': true});
    expect(speaker.spoken.last, startsWith('Paraderos cerca de ti.'));
  });

  testWidgets('results survive switching tabs', (tester) async {
    await pumpMoverme(tester);
    await tapButton(tester, 'Usar mi ubicación');
    await tester.tap(find.byKey(const ValueKey('tab-Mercado')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('tab-Moverme')));
    await tester.pumpAndSettle();
    await reveal(tester, find.text('AV. Chile'));
    expect(find.text('AV. Chile'), findsOneWidget);
    expect(catalog.refreshes, 1);
    expect(location.requests, 1);
  });

  testWidgets('at Máxima on a 360 dp phone nothing overflows', (tester) async {
    await tester.runAsync(() async {
      final loader = FontLoader('Geist');
      for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
        final bytes = File('assets/fonts/Geist-$weight.ttf').readAsBytesSync();
        loader.addFont(Future.value(ByteData.sublistView(bytes)));
      }
      await loader.load();
    });
    tester.view.physicalSize = const Size(720, 1600);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await pumpMoverme(tester, saved: {'mirador.text_size': 'max'});
    expect(tester.takeException(), isNull);
    await tapButton(tester, 'Usar mi ubicación');
    expect(tester.takeException(), isNull);
    await tapButton(tester, 'Escribir una estación');
    expect(tester.takeException(), isNull);
    location.access = LocationAccess.deniedForever;
    await tapButton(tester, 'Usar mi ubicación');
    expect(tester.takeException(), isNull);
  });
}
