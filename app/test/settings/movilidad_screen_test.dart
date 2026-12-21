import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mirador/src/settings/movilidad_screen.dart';
import 'package:mirador/src/settings/settings.dart';
import 'package:mirador/src/settings/settings_cubit.dart';
import 'package:mirador/src/settings/settings_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../shell/fakes.dart';
import '../support/mirador_test_app.dart';

void main() {
  late SettingsCubit settings;
  late SharedPreferences prefs;

  Future<void> pumpApp(
    WidgetTester tester, {
    Map<String, Object> saved = const {},
    Set<Movilidad>? movilidad,
  }) async {
    tester.view.physicalSize = const Size(780, 1800);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({
      'mirador.install_number': 'K7QP-3M9X',
      ...saved,
    });
    prefs = await SharedPreferences.getInstance();
    settings = SettingsCubit(SettingsStore(prefs));
    await settings.load();
    await tester.pumpWidget(
      miradorTestApp(
        settings: settings,
        speaker: FakeSpeaker(),
        movilidad: movilidad,
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tapAt(WidgetTester tester, Finder target) async {
    await tester.ensureVisible(target);
    await tester.pump();
    await tester.tap(target);
    await tester.pump();
  }

  Finder tile(String label) => find.bySemanticsLabel(RegExp('^$label'));

  testWidgets('the first run asks how the person moves and hides the tabs', (
    tester,
  ) async {
    await pumpApp(tester);
    expect(find.byKey(const ValueKey('screen-movilidad')), findsOneWidget);
    expect(find.text('¿Cómo te mueves por la ciudad?'), findsOneWidget);
    expect(
      find.text(
        'Elige todas las que uses. Mirador te muestra solo lo que te sirve.',
      ),
      findsOneWidget,
    );
    expect(find.text('Listo, ver mi día'), findsOneWidget);
    expect(find.byKey(const ValueKey('tab-Hoy')), findsNothing);
  });

  testWidgets('it is not shown when the profile was already answered', (
    tester,
  ) async {
    await pumpApp(
      tester,
      saved: {
        'mirador.movilidad': ['carro'],
      },
    );
    expect(find.byKey(const ValueKey('screen-movilidad')), findsNothing);
    expect(find.byKey(const ValueKey('tab-Hoy')), findsOneWidget);
    expect(settings.state.movilidad, {Movilidad.carro});
  });

  testWidgets('an empty answer counts as answered', (tester) async {
    await pumpApp(tester, saved: {'mirador.movilidad': <String>[]});
    expect(find.byKey(const ValueKey('screen-movilidad')), findsNothing);
  });

  testWidgets('it lists the five ways with their sublabels and drawn icons', (
    tester,
  ) async {
    await pumpApp(tester);
    for (final (label, sub) in [
      ('Bus o TransMilenio', 'Te digo a qué hora pasa'),
      ('Carro', 'Pico y placa'),
      ('Moto', 'Pico y placa'),
      ('Bicicleta', 'Aire y ciclovía'),
      ('A pie', 'Aire y WiFi gratis'),
    ]) {
      expect(find.text(label), findsOneWidget);
      expect(find.text(sub), findsWidgets);
    }
    expect(
      find.byWidgetPredicate(
        (w) => w is CustomPaint && w.painter is MovilidadIconPainter,
      ),
      findsNWidgets(5),
    );
  });

  testWidgets(
    'Bus starts chosen, tiles toggle, and nothing saves until Listo',
    (tester) async {
      await pumpApp(tester);
      final handle = tester.ensureSemantics();
      bool on(String label) => tester
          .getSemantics(tile(label))
          .flagsCollection
          .isToggled
          .name
          .contains('isTrue');
      expect(on('Bus o TransMilenio'), isTrue);
      expect(on('Carro'), isFalse);
      await tapAt(tester, find.text('Carro'));
      await tapAt(tester, find.text('Bus o TransMilenio'));
      await tester.pump();
      expect(on('Carro'), isTrue);
      expect(on('Bus o TransMilenio'), isFalse);
      expect(prefs.getStringList('mirador.movilidad'), isNull);
      expect(settings.state.movilidad, isNull);
      handle.dispose();
    },
  );

  testWidgets('Listo saves the choices and shows the app', (tester) async {
    await pumpApp(tester);
    await tapAt(tester, find.text('Moto'));
    await tapAt(tester, find.text('A pie'));
    await tester.pump();
    await tapAt(tester, find.text('Listo, ver mi día'));
    await tester.pumpAndSettle();
    expect(settings.state.movilidad, {
      Movilidad.bus,
      Movilidad.moto,
      Movilidad.pie,
    });
    expect(prefs.getStringList('mirador.movilidad'), ['bus', 'moto', 'pie']);
    expect(find.byKey(const ValueKey('screen-movilidad')), findsNothing);
    expect(find.byKey(const ValueKey('screen-hoy')), findsOneWidget);
  });

  testWidgets('choosing nothing is allowed and is remembered', (tester) async {
    await pumpApp(tester);
    await tapAt(tester, find.text('Bus o TransMilenio'));
    await tapAt(tester, find.text('Listo, ver mi día'));
    await tester.pumpAndSettle();
    expect(settings.state.movilidad, isEmpty);
    expect(prefs.getStringList('mirador.movilidad'), isEmpty);
    expect(find.byKey(const ValueKey('tab-Hoy')), findsOneWidget);
  });

  testWidgets('Letra grande sets the large text size and Normal when off', (
    tester,
  ) async {
    await pumpApp(tester);
    double scale() =>
        MediaQuery.textScalerOf(
          tester.element(find.byKey(const ValueKey('screen-movilidad'))),
        ).scale(10) /
        10;
    CkSwitch letra() => tester.widget<CkSwitch>(find.byType(CkSwitch));
    expect(letra().value, isFalse);
    await tapAt(tester, find.byType(CkSwitch));
    await tester.pumpAndSettle();
    expect(settings.state.textSize, TextSize.large);
    expect(prefs.getString('mirador.text_size'), 'large');
    expect(letra().value, isTrue);
    expect(scale(), closeTo(1.25, 0.001));
    await tapAt(tester, find.byType(CkSwitch));
    await tester.pumpAndSettle();
    expect(settings.state.textSize, TextSize.normal);
    expect(letra().value, isFalse);
  });

  testWidgets('Ajustes has Cómo te mueves and reopens the same screen', (
    tester,
  ) async {
    await pumpApp(
      tester,
      saved: {
        'mirador.movilidad': ['bus', 'bici'],
      },
    );
    await tester.tap(find.byKey(const ValueKey('tab-Ajustes')));
    await tester.pumpAndSettle();
    expect(find.text('Cómo te mueves'), findsOneWidget);
    expect(find.text('Bus · Bici'), findsOneWidget);
    await tapAt(tester, find.text('Cómo te mueves'));
    await tester.pumpAndSettle();
    expect(find.text('¿Cómo te mueves por la ciudad?'), findsOneWidget);
    final handle = tester.ensureSemantics();
    expect(
      tester
          .getSemantics(tile('Bicicleta'))
          .flagsCollection
          .isToggled
          .name
          .contains('isTrue'),
      isTrue,
    );
    handle.dispose();
    await tapAt(tester, find.text('Bicicleta'));
    await tapAt(tester, find.text('A pie'));
    await tapAt(tester, find.text('Listo, ver mi día'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('screen-movilidad')), findsNothing);
    expect(find.text('Bus · A pie'), findsOneWidget);
    expect(prefs.getStringList('mirador.movilidad'), ['bus', 'pie']);
  });

  testWidgets('the app test helper answers the profile unless a test asks', (
    tester,
  ) async {
    await pumpApp(tester, movilidad: {Movilidad.carro});
    expect(find.byKey(const ValueKey('screen-movilidad')), findsNothing);
    expect(settings.state.movilidad, {Movilidad.carro});
  });
}
