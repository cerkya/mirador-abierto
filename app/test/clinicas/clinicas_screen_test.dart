import 'dart:io';

import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mirador/src/clinicas/clinica_mapa.dart';
import 'package:mirador/src/clinicas/clinicas_copy.dart';
import 'package:mirador/src/settings/settings_cubit.dart';
import 'package:mirador/src/settings/settings_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../shell/fakes.dart';
import '../support/mirador_test_app.dart';
import 'fakes.dart';

Future<void> loadFonts(WidgetTester tester) => tester.runAsync(() async {
  final loader = FontLoader('Geist');
  for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
    final bytes = File('assets/fonts/Geist-$weight.ttf').readAsBytesSync();
    loader.addFont(Future.value(ByteData.sublistView(bytes)));
  }
  await loader.load();
});

void main() {
  late FakeClinicasApi api;
  late List<Uri> abiertas;
  late FakeSpeaker speaker;

  Future<void> pumpClinicas(
    WidgetTester tester, {
    Map<String, Object> saved = const {},
  }) async {
    tester.view.physicalSize = const Size(720, 1600);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues(saved);
    final settings = SettingsCubit(
      SettingsStore(await SharedPreferences.getInstance()),
    );
    await settings.load();
    speaker = FakeSpeaker();
    await tester.pumpWidget(
      miradorTestApp(
        settings: settings,
        speaker: speaker,
        features: fakeFeatures(clinicas: api),
        openUrl: (url) async {
          abiertas.add(url);
          return true;
        },
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('tab-Revisar')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Clínica'));
    await tester.pumpAndSettle();
  }

  Finder scrollable() => find
      .descendant(
        of: find.byKey(const ValueKey('screen-revisar')),
        matching: find.byType(Scrollable),
      )
      .first;

  Future<void> reveal(WidgetTester tester, Finder target) async {
    await tester.scrollUntilVisible(target, 200, scrollable: scrollable());
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
  }

  Future<void> buscar(
    WidgetTester tester,
    String consulta, {
    String municipio = '',
  }) async {
    await reveal(tester, find.text('Nombre o NIT'));
    await tester.enterText(find.byType(TextField).at(0), consulta);
    await tester.enterText(find.byType(TextField).at(1), municipio);
    await reveal(tester, find.text('Revisar en el REPS'));
    await tester.tap(find.text('Revisar en el REPS'));
    await tester.pumpAndSettle();
  }

  setUp(() {
    api = FakeClinicasApi();
    abiertas = [];
    ClinicaMapa.debugTileProvider = FakeTileProvider();
    addTearDown(() => ClinicaMapa.debugTileProvider = null);
  });

  group('the town chosen in Ajustes', () {
    const cali = {
      'mirador.municipio': [
        '76001',
        'Santiago de Cali',
        'Valle del Cauca',
        'Cali',
      ],
    };

    Future<void> revisar(WidgetTester tester, String consulta) async {
      await reveal(tester, find.text('Nombre o NIT'));
      await tester.enterText(find.byType(TextField).at(0), consulta);
      await reveal(tester, find.text('Revisar en el REPS'));
      await tester.tap(find.text('Revisar en el REPS'));
      await tester.pumpAndSettle();
    }

    testWidgets('fills the town field and is sent with the search', (
      tester,
    ) async {
      await pumpClinicas(tester, saved: cali);
      final campo = tester.widget<TextField>(find.byType(TextField).at(1));
      expect(campo.controller!.text, 'Cali');
      await revisar(tester, 'valle del lili');
      expect(api.buscadas, [('valle del lili', 'Cali')]);
    });

    testWidgets('clearing the town searches the whole country', (tester) async {
      await pumpClinicas(tester, saved: cali);
      await buscar(tester, 'valle del lili');
      expect(api.buscadas, [('valle del lili', null)]);
    });

    testWidgets('with no town chosen the field starts empty, as before', (
      tester,
    ) async {
      await pumpClinicas(tester);
      final campo = tester.widget<TextField>(find.byType(TextField).at(1));
      expect(campo.controller!.text, isEmpty);
      await revisar(tester, 'san rafael');
      expect(api.buscadas, [('san rafael', null)]);
    });
  });

  testWidgets('a site found in the REPS reads as enabled, in plain words', (
    tester,
  ) async {
    api.onBuscar = (_, _) async => busqueda([sanRafael]);
    await pumpClinicas(tester);
    expect(find.text(clinicasTitle), findsOneWidget);
    await buscar(tester, 'san rafael', municipio: 'Leticia');
    expect(api.buscadas, [('san rafael', 'Leticia')]);
    for (final texto in [
      clinicaHabilitadaTitle,
      clinicaConfirmaMessage,
      'Datos del REPS con corte al 12 mar. 2026.',
      'E.S.E. HOSPITAL SAN RAFAEL DE LETICIA',
      'Sede: E.S.E. HOSPITAL SAN RAFAEL',
      'Tipo: Clínica, hospital o centro de salud (IPS)',
      'Pública, Empresa Social del Estado (ESE)',
      'Dirección: CRA 10 # 13-78',
      'LETICIA, Amazonas',
      'NIT: 838000096',
      'Código en el REPS: 910010001901',
      clinicaServiciosMessage,
    ]) {
      await reveal(tester, find.text(texto));
      expect(find.text(texto), findsOneWidget, reason: texto);
    }
    await reveal(tester, find.text('Ver en el REPS'));
    await tester.tap(find.text('Ver en el REPS'));
    await tester.pump();
    expect(abiertas, [Uri.parse(urlReps)]);
  });

  group('map and actions', () {
    testWidgets('a site with coordinates shows its map and both pills', (
      tester,
    ) async {
      api.onBuscar = (_, _) async => busqueda([conUbicacion]);
      await pumpClinicas(tester);
      await buscar(tester, 'country');
      await reveal(tester, find.text('Cómo llegar'));
      expect(find.byType(FlutterMap), findsOneWidget);
      expect(find.byType(CkMapAttribution), findsOneWidget);
      expect(find.byKey(const ValueKey('clinica-pin')), findsOneWidget);
      expect(find.text('Llamar'), findsOneWidget);
      expect(
        tester.getSize(find.widgetWithText(CkButton, 'Cómo llegar')).height,
        greaterThanOrEqualTo(44),
      );
      expect(
        tester.getSize(find.widgetWithText(CkButton, 'Llamar')).height,
        greaterThanOrEqualTo(44),
      );
    });

    testWidgets('Cómo llegar opens a maps link on the coordinates', (
      tester,
    ) async {
      api.onBuscar = (_, _) async => busqueda([conUbicacion]);
      await pumpClinicas(tester);
      await buscar(tester, 'country');
      await reveal(tester, find.text('Cómo llegar'));
      await tester.tap(find.text('Cómo llegar'));
      await tester.pump();
      expect(abiertas, [
        Uri.parse(
          'https://www.google.com/maps/search/?api=1&query=4.6697%2C-74.0556',
        ),
      ]);
    });

    testWidgets('Llamar dials the phone', (tester) async {
      api.onBuscar = (_, _) async => busqueda([conUbicacion]);
      await pumpClinicas(tester);
      await buscar(tester, 'country');
      await reveal(tester, find.text('Llamar'));
      await tester.tap(find.text('Llamar'));
      await tester.pump();
      expect(abiertas, [Uri(scheme: 'tel', path: '6017000000')]);
    });

    testWidgets('an address with no coordinates has no map and no Llamar', (
      tester,
    ) async {
      api.onBuscar = (_, _) async => busqueda([soloDireccion]);
      await pumpClinicas(tester);
      await buscar(tester, 'norte');
      await reveal(tester, find.text('Cómo llegar'));
      expect(find.byType(FlutterMap), findsNothing);
      expect(find.text('Llamar'), findsNothing);
      await tester.tap(find.text('Cómo llegar'));
      await tester.pump();
      expect(abiertas, [
        Uri.parse(
          'https://www.google.com/maps/search/?api=1&query='
          'CALLE+100+%23+15-20%2C+BOGOTA%2C+Bogot%C3%A1+D.C.',
        ),
      ]);
    });

    testWidgets('a site with no address and no coordinates has neither', (
      tester,
    ) async {
      api.onBuscar = (_, _) async => busqueda([anaRuiz]);
      await pumpClinicas(tester);
      await buscar(tester, 'ana ruiz');
      await reveal(tester, find.text('ANA MARIA RUIZ'));
      expect(find.byType(FlutterMap), findsNothing);
      expect(find.text('Cómo llegar'), findsNothing);
      expect(find.text('Llamar'), findsNothing);
    });
  });

  testWidgets('a professional shows the name and town, never a number', (
    tester,
  ) async {
    api.onBuscar = (_, _) async => busqueda([anaRuiz]);
    await pumpClinicas(tester);
    await buscar(tester, 'ana ruiz');
    await reveal(tester, find.text('ANA MARIA RUIZ'));
    expect(
      find.text('Tipo: Profesional de la salud independiente'),
      findsOneWidget,
    );
    expect(find.textContaining('NIT:'), findsNothing);
    expect(find.textContaining('Dirección:'), findsNothing);
  });

  testWidgets('nothing found says so and points to the REPS', (tester) async {
    await pumpClinicas(tester);
    await buscar(tester, 'Clínica Fantasma');
    await reveal(tester, find.text(clinicaNoEncontradaTitle));
    expect(find.text(clinicaNoEncontradaTitle), findsOneWidget);
    expect(
      find.text(clinicaNoEncontradaMessage('Clínica Fantasma', '2026-03-12')),
      findsOneWidget,
    );
    await reveal(tester, find.text('Buscar en el REPS'));
    await tester.tap(find.text('Buscar en el REPS'));
    await tester.pump();
    expect(abiertas, [Uri.parse(urlReps)]);
  });

  testWidgets('reads the verdict aloud', (tester) async {
    api.onBuscar = (_, _) async => busqueda([sanRafael]);
    await pumpClinicas(tester);
    await buscar(tester, 'san rafael');
    await tester.tap(find.bySemanticsLabel('Escuchar esta pantalla'));
    await tester.pumpAndSettle();
    expect(speaker.spoken.last, contains(clinicaHabilitadaTitle));
    expect(
      speaker.spoken.last,
      contains('E.S.E. HOSPITAL SAN RAFAEL DE LETICIA'),
    );
  });

  testWidgets('saves nothing on the phone', (tester) async {
    api.onBuscar = (_, _) async => busqueda([sanRafael]);
    await pumpClinicas(tester);
    final prefs = await SharedPreferences.getInstance();
    final antes = {for (final k in prefs.getKeys()) k: prefs.get(k)};
    await buscar(tester, 'san rafael', municipio: 'Leticia');
    expect({for (final k in prefs.getKeys()) k: prefs.get(k)}, antes);
  });

  testWidgets('five pills fit a 360 dp phone at Máxima', (tester) async {
    await loadFonts(tester);
    await pumpClinicas(tester, saved: {'mirador.text_size': 'max'});
    expect(tester.takeException(), isNull);
    expect(find.text(clinicasTitle), findsOneWidget);
    expect(
      tester.getSize(find.byKey(const ValueKey('revisar-modos'))).height,
      greaterThanOrEqualTo(44),
    );
    for (final choice in ['Empresa', 'Medicina', 'Clínica', 'Obra', 'Quejas']) {
      final label = tester.renderObject<RenderParagraph>(
        find.descendant(
          of: find.byKey(const ValueKey('revisar-modos')),
          matching: find.text(choice),
        ),
      );
      expect(label.didExceedMaxLines, isFalse, reason: '$choice is cut');
    }
    expect(
      tester.getSemantics(find.bySemanticsLabel('Clínica')),
      isSemantics(
        label: 'Clínica',
        isButton: true,
        isSelected: true,
        hasTapAction: true,
      ),
    );
    await tester.tap(find.text('Empresa'));
    await tester.pumpAndSettle();
    expect(find.text(clinicasTitle), findsNothing);
  });

  testWidgets('a found site fits a 360 dp phone at Máxima', (tester) async {
    await loadFonts(tester);
    api.onBuscar = (_, _) async => busqueda([sanRafael, anaRuiz]);
    await pumpClinicas(tester, saved: {'mirador.text_size': 'max'});
    await buscar(tester, 'san rafael');
    for (final target in [
      find.text(clinicaHabilitadaTitle),
      find.text('Código en el REPS: 910010001901'),
      find.text(clinicaServiciosMessage),
      find.text('Ver en el REPS').first,
      find.text('ANA MARIA RUIZ'),
    ]) {
      await reveal(tester, target);
      expect(tester.takeException(), isNull);
    }
  });
}
