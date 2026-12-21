import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mirador/src/paraderos/paraderos_cubit.dart';
import 'package:mirador/src/settings/settings_cubit.dart';
import 'package:mirador/src/settings/settings_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/mirador_test_app.dart';
import 'fakes.dart';

void main() {
  late FakeSpeaker speaker;
  late SettingsCubit settings;

  Future<void> pumpApp(
    WidgetTester tester, [
    Map<String, Object> saved = const {},
  ]) async {
    SharedPreferences.setMockInitialValues({
      'mirador.install_number': 'K7QP-3M9X',
      ...saved,
    });
    settings = SettingsCubit(
      SettingsStore(await SharedPreferences.getInstance()),
    );
    await settings.load();
    speaker = FakeSpeaker();
    await tester.pumpWidget(
      miradorTestApp(settings: settings, speaker: speaker),
    );
    await tester.pumpAndSettle();
  }

  Future<void> openAjustes(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey('tab-Ajustes')));
    await tester.pumpAndSettle();
  }

  testWidgets('the top bar has Escuchar and Avisos, and there are five tabs', (
    tester,
  ) async {
    await pumpApp(tester);
    expect(find.bySemanticsLabel('Escuchar esta pantalla'), findsOneWidget);
    expect(find.bySemanticsLabel('Avisos'), findsOneWidget);
    expect(find.byTooltip('Ajustes'), findsNothing);
    for (final tab in ['Hoy', 'Moverme', 'Mercado', 'Revisar', 'Ajustes']) {
      expect(find.byKey(ValueKey('tab-$tab')), findsOneWidget);
    }
    expect(find.byKey(const ValueKey('tab-Quejas')), findsNothing);
    expect(find.text('Hoy'), findsWidgets);
  });

  testWidgets('Ajustes opens in place, under the tab bar and the top bar', (
    tester,
  ) async {
    await pumpApp(tester);
    await openAjustes(tester);
    expect(find.byKey(const ValueKey('screen-ajustes')), findsOneWidget);
    expect(find.byType(AppBar), findsNothing);
    expect(find.byKey(const ValueKey('tab-Hoy')), findsOneWidget);
    expect(find.bySemanticsLabel('Escuchar esta pantalla'), findsOneWidget);
    expect(find.text('Cómo te mueves'), findsOneWidget);
  });

  testWidgets('Quejas stays reachable as a segment of Revisar', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.byKey(const ValueKey('tab-Revisar')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('screen-quejas')), findsNothing);
    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey('revisar-modos')),
        matching: find.text('Quejas'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('screen-quejas')), findsOneWidget);
    expect(find.byKey(const ValueKey('screen-revisar')), findsOneWidget);
  });

  testWidgets('Escuchar in the Quejas segment reads the quejas screen', (
    tester,
  ) async {
    await pumpApp(tester);
    await tester.tap(find.byKey(const ValueKey('tab-Revisar')));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey('revisar-modos')),
        matching: find.text('Quejas'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Escuchar esta pantalla'));
    await tester.pumpAndSettle();
    expect(speaker.spoken.last, startsWith('Quejas.'));
  });

  testWidgets('every screen title starts at the same left edge', (
    tester,
  ) async {
    await pumpApp(tester);
    final edges = <String, double>{};
    for (final tab in ['Hoy', 'Moverme', 'Mercado', 'Revisar', 'Ajustes']) {
      await tester.tap(find.byKey(ValueKey('tab-$tab')));
      await tester.pumpAndSettle();
      final title = find.descendant(
        of: find.byKey(ValueKey('screen-${tab.toLowerCase()}')),
        matching: find.text(tab),
      );
      edges[tab] = tester.getTopLeft(title.first).dx;
    }
    await tester.tap(find.bySemanticsLabel('Avisos'));
    await tester.pumpAndSettle();
    edges['Avisos'] = tester
        .getTopLeft(
          find.descendant(
            of: find.byKey(const ValueKey('screen-avisos')),
            matching: find.text('Avisos'),
          ),
        )
        .dx;
    expect(edges.values.toSet(), {20.0}, reason: '$edges');
  });

  testWidgets('a tab opens its screen', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.byKey(const ValueKey('tab-Revisar')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('screen-revisar')), findsOneWidget);
    expect(find.byKey(const ValueKey('screen-hoy')), findsNothing);
  });

  testWidgets('Mercado keeps its own screen', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.byKey(const ValueKey('tab-Mercado')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('screen-mercado')), findsOneWidget);
    expect(find.byKey(const ValueKey('screen-moverme')), findsNothing);
  });

  testWidgets('Moverme opens the nearby stops screen', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.byKey(const ValueKey('tab-Moverme')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('screen-moverme')), findsOneWidget);
    expect(find.text('Paraderos cerca de ti'), findsOneWidget);
  });

  testWidgets('Ajustes shows Pantalla, read-aloud and the install number', (
    tester,
  ) async {
    await pumpApp(tester);
    await openAjustes(tester);
    expect(find.text('Pantalla'), findsOneWidget);
    expect(find.text('Tema'), findsOneWidget);
    expect(find.text('Tamaño de letra'), findsOneWidget);
    expect(find.text('Leer cada pantalla en voz alta'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('K7QP-3M9X'),
      200,
      scrollable: find
          .descendant(
            of: find.byKey(const ValueKey('screen-ajustes')),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(find.text('Número de esta instalación'), findsOneWidget);
  });

  testWidgets('choosing Oscuro turns the app dark and is saved', (
    tester,
  ) async {
    await pumpApp(tester);
    await openAjustes(tester);
    await tester.tap(find.text('Tema'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Oscuro'));
    await tester.pumpAndSettle();
    final context = tester.element(find.text('Oscuro'));
    expect(Theme.of(context).brightness, Brightness.dark);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('mirador.theme'), 'dark');
  });

  testWidgets('Automático follows the phone', (tester) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    await pumpApp(tester);
    expect(
      Theme.of(tester.element(find.byType(Scaffold).first)).brightness,
      Brightness.dark,
    );
  });

  testWidgets('Máxima makes the text 200 % and Normal follows the phone', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pumpApp(tester);
    double scale() =>
        MediaQuery.textScalerOf(
          tester.element(find.byType(Scaffold).first),
        ).scale(10) /
        10;
    expect(scale(), closeTo(1.3, 0.001));
    await openAjustes(tester);
    await tester.tap(find.text('Tamaño de letra'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Máxima'));
    await tester.pumpAndSettle();
    expect(scale(), closeTo(2.0, 0.001));
    expect(find.text('Así se ve'), findsOneWidget);
    expect(find.text('Igual que el teléfono · ahora 130 %'), findsOneWidget);
  });

  testWidgets('every text size option is listed', (tester) async {
    await pumpApp(tester);
    await openAjustes(tester);
    await tester.tap(find.text('Tamaño de letra'));
    await tester.pumpAndSettle();
    for (final label in [
      'Pequeña',
      'Normal',
      'Grande',
      'Muy grande',
      'Máxima',
    ]) {
      expect(find.text(label), findsOneWidget);
    }
  });

  testWidgets(
    'Escuchar reads the screen, shows what it says, and Parar stops',
    (tester) async {
      await pumpApp(tester);
      await tester.tap(find.bySemanticsLabel('Escuchar esta pantalla'));
      await tester.pumpAndSettle();
      expect(speaker.spoken.single, startsWith('Hoy.'));
      expect(find.text('Parar'), findsOneWidget);
      await tester.tap(find.text('Parar'));
      await tester.pumpAndSettle();
      expect(speaker.stops, 1);
      expect(find.text('Parar'), findsNothing);
    },
  );

  testWidgets('the caption goes away when the speech ends', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.bySemanticsLabel('Escuchar esta pantalla'));
    await tester.pumpAndSettle();
    speaker.finish();
    await tester.pumpAndSettle();
    expect(find.text('Parar'), findsNothing);
  });

  testWidgets('with auto read-aloud on, opening a tab reads it', (
    tester,
  ) async {
    await pumpApp(tester, {'mirador.auto_read': true});
    await tester.tap(find.byKey(const ValueKey('tab-Moverme')));
    await tester.pumpAndSettle();
    final moverme = tester
        .element(find.byKey(const ValueKey('screen-moverme')))
        .read<ParaderosCubit>();
    expect(speaker.spoken.last, moverme.state.spoken);
  });

  testWidgets('with auto read-aloud off, opening a tab stays quiet', (
    tester,
  ) async {
    await pumpApp(tester);
    await tester.tap(find.byKey(const ValueKey('tab-Mercado')));
    await tester.pumpAndSettle();
    expect(speaker.spoken, isEmpty);
  });

  testWidgets(
    'at Máxima on a 360 dp phone nothing overflows and the title stays',
    (tester) async {
      await tester.runAsync(() async {
        final loader = FontLoader('Geist');
        for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
          final bytes = File(
            'assets/fonts/Geist-$weight.ttf',
          ).readAsBytesSync();
          loader.addFont(Future.value(ByteData.sublistView(bytes)));
        }
        await loader.load();
      });
      tester.view.physicalSize = const Size(720, 1600);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      await pumpApp(tester, {'mirador.text_size': 'max'});
      expect(tester.takeException(), isNull);
      final logo = find.bySemanticsLabel('Mirador, inicio');
      expect(logo, findsOneWidget);
      final title = tester.getRect(logo);
      final listen = tester.getRect(
        find.bySemanticsLabel('Escuchar esta pantalla'),
      );
      expect(title.right, lessThanOrEqualTo(listen.left));
      Finder tabLabel(String tab) => find.descendant(
        of: find.byKey(ValueKey('tab-$tab')),
        matching: find.text(tab),
      );
      final oneLine = tester.getSize(tabLabel('Hoy')).height;
      for (final tab in ['Moverme', 'Mercado', 'Revisar', 'Ajustes']) {
        expect(
          tester.getSize(tabLabel(tab)).height,
          oneLine,
          reason: '$tab wraps',
        );
      }
      final body = MediaQuery.textScalerOf(
        tester.element(find.byKey(const ValueKey('screen-hoy'))),
      );
      expect(body.scale(10) / 10, closeTo(2.0, 0.001));
    },
  );
}
