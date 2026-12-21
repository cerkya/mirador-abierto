import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mirador/src/mercado/mercado_cubit.dart';
import 'package:mirador/src/mercado/mercado_screen.dart';
import 'package:mirador/src/mercado/mercado_state.dart';
import 'package:mirador/src/mercado/precio_models.dart';
import 'package:mirador/src/read_aloud/read_aloud_cubit.dart';
import 'package:mirador/src/settings/settings_cubit.dart';
import 'package:mirador/src/settings/settings_store.dart';
import 'package:mirador/src/ui/mirador_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../shell/fakes.dart';
import '../support/mirador_test_app.dart';
import 'fake_mercado_api.dart';
import 'historia_test.dart' show conHistoria;

Boletin _boletin() => Boletin(
  fecha: DateTime(2026, 11, 30),
  items: [
    conHistoria(tomate, [2000, 2100, 2205, 2000]),
    conHistoria(papa, [1000, 1000, 900, 950]),
    huevo,
  ],
);

void main() {
  group('MercadoCubit selection', () {
    Future<MercadoCubit> cargado() async {
      final api = FakeMercadoApi()..onBoletin = () async => _boletin();
      final cubit = MercadoCubit(api, () => DateTime(2026, 11, 30, 15));
      await cubit.load();
      return cubit;
    }

    test(
      'defaults to the first product with a line, on the latest week',
      () async {
        final cubit = await cargado();
        final l = cubit.state.lectura!;
        expect(l.producto, 'Tomate milano');
        expect(l.cifra, r'$2.000');
        expect(l.cuando, 'esta semana');
        expect(l.delta, '▼ Bajó 9% esa semana');
        expect(l.variacion, Variacion.baja);
      },
    );

    test('picking a week moves the number, the label and the delta', () async {
      final cubit = await cargado();
      cubit.elegirSemana(2);
      final l = cubit.state.lectura!;
      expect(l.cifra, r'$2.205');
      expect(l.cuando, 'hace 1 semana');
      expect(l.delta, '▲ Subió 5% esa semana');
      cubit.elegirSemana(0);
      expect(cubit.state.lectura!.cuando, 'hace 3 semanas');
      expect(cubit.state.lectura!.delta, 'Primera semana de la línea');
      cubit.elegirSemana(99);
      expect(cubit.state.lectura!.cuando, 'esta semana');
    });

    test('a flat week says Igual', () async {
      final cubit = await cargado();
      cubit.seleccionar('PAPA PASTUSA');
      cubit.elegirSemana(1);
      expect(cubit.state.lectura!.delta, '= Igual que la semana anterior');
    });

    test('picking another product resets to the latest week', () async {
      final cubit = await cargado();
      cubit.elegirSemana(0);
      cubit.seleccionar('PAPA PASTUSA');
      final l = cubit.state.lectura!;
      expect(l.producto, 'Papa pastusa');
      expect(l.cuando, 'esta semana');
      expect(l.cifra, r'$950');
    });

    test('a product without libra history shows its unit, no line', () async {
      final cubit = await cargado();
      cubit.seleccionar('HUEVO ROJO AA');
      final l = cubit.state.lectura!;
      expect(l.hayLinea, isFalse);
      expect(l.cifra, r'$15.000');
      expect(l.unidad, 'por 30 unidades');
      expect(l.delta, '= Igual que la semana anterior');
    });

    test('searching keeps the picked product and week', () async {
      final cubit = await cargado();
      cubit.elegirSemana(1);
      cubit.search('papa');
      expect(cubit.state.lectura!.cuando, 'hace 2 semanas');
      expect(cubit.state.visibles.length, 1);
    });

    test(
      'staples come before other products in the default and picks',
      () async {
        const aguacate = Precio(
          producto: 'AGUACATE HASS',
          presentacion: 'TONELADA',
          cantidad: 1,
          precioExtra: 6500000,
          precioPrimera: 6500000,
          libraExtra: 3250,
          libraPrimera: 3250,
          variacion: Variacion.baja,
        );
        final api = FakeMercadoApi()
          ..onBoletin = () async => Boletin(
            fecha: DateTime(2026, 11, 30),
            items: [
              conHistoria(aguacate, [4000, 3250]),
              conHistoria(tomate, [2000, 2100]),
              conHistoria(papa, [1000, 950]),
            ],
          );
        final cubit = MercadoCubit(api, () => DateTime(2026, 11, 30, 15));
        await cubit.load();
        expect(cubit.state.lectura!.producto, 'Tomate milano');
        expect(
          [for (final p in cubit.state.rapidos) p.producto],
          ['TOMATE MILANO', 'PAPA PASTUSA', 'AGUACATE HASS'],
        );
      },
    );

    test('quick picks need two products with a line', () async {
      final cubit = await cargado();
      expect(cubit.state.rapidos.length, 2);
      const un = MercadoState();
      expect(un.rapidos, isEmpty);
    });
  });

  group('on screen', () {
    Future<void> pump(
      WidgetTester tester, {
      Boletin? boletin,
      double escala = 1,
      bool sinAnimar = false,
    }) async {
      tester.view.physicalSize = const Size(360, 3000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({});
      final settings = SettingsCubit(
        SettingsStore(await SharedPreferences.getInstance()),
      );
      await settings.load();
      final api = FakeMercadoApi()
        ..onBoletin = () async => boletin ?? _boletin();
      await tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData(
            size: const Size(360, 3000),
            textScaler: TextScaler.linear(escala),
            disableAnimations: sinAnimar,
          ),
          child: miradorTestApp(
            settings: settings,
            speaker: FakeSpeaker(),
            features: fakeFeatures(
              mercado: api,
              now: () => DateTime(2026, 11, 30, 15),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('tab-Mercado')));
      await tester.pumpAndSettle();
    }

    Finder grande() => find.byKey(const ValueKey('precio-grande'));
    String cifra(WidgetTester t) => t.widget<Text>(grande()).data!;

    testWidgets('shows chips, the big price per libra and the footnote', (
      tester,
    ) async {
      await pump(tester);
      expect(find.byKey(const ValueKey('chip-TOMATE MILANO')), findsOneWidget);
      expect(find.byKey(const ValueKey('chip-PAPA PASTUSA')), findsOneWidget);
      expect(find.byKey(const ValueKey('chip-HUEVO ROJO AA')), findsNothing);
      expect(cifra(tester), r'$2.000');
      expect(find.text('Tomate milano · esta semana'), findsOneWidget);
      expect(find.text('la libra'), findsOneWidget);
      expect(find.text('▼ Bajó 9% esa semana'), findsOneWidget);
      expect(
        find.text(
          'Precio por libra en Corabastos (mayorista). '
          'En la tienda suele ser más caro.',
          skipOffstage: false,
        ),
        findsOneWidget,
      );
    });

    testWidgets('a chip switches the product', (tester) async {
      await pump(tester);
      final chip = find.byKey(const ValueKey('chip-PAPA PASTUSA'));
      await tester.ensureVisible(chip);
      await tester.pumpAndSettle();
      await tester.tap(chip);
      await tester.pumpAndSettle();
      expect(cifra(tester), r'$950');
      expect(find.text('Papa pastusa · esta semana'), findsOneWidget);
    });

    testWidgets('a tap on the chart picks the week', (tester) async {
      await pump(tester);
      final chart = find.byKey(const ValueKey('precio-chart'));
      final caja = tester.getRect(chart);
      await tester.tapAt(Offset(caja.left + 6, caja.center.dy));
      await tester.pumpAndSettle();
      expect(cifra(tester), r'$2.000');
      expect(find.text('Tomate milano · hace 3 semanas'), findsOneWidget);
      await tester.tapAt(Offset(caja.left + caja.width * 0.5, caja.center.dy));
      await tester.pumpAndSettle();
      expect(cifra(tester), r'$2.205');
      expect(find.text('▲ Subió 5% esa semana'), findsOneWidget);
    });

    testWidgets('dragging along the chart follows the finger', (tester) async {
      await pump(tester);
      final chart = find.byKey(const ValueKey('precio-chart'));
      final caja = tester.getRect(chart);
      final gesto = await tester.startGesture(
        Offset(caja.right - 6, caja.center.dy),
      );
      await gesto.moveTo(Offset(caja.left + caja.width * 0.4, caja.center.dy));
      await tester.pump();
      expect(find.text('Tomate milano · hace 2 semanas'), findsOneWidget);
      expect(cifra(tester), r'$2.100');
      await gesto.up();
      await tester.pumpAndSettle();
    });

    testWidgets('the chart exposes the week to assistive tech', (tester) async {
      final handle = tester.ensureSemantics();
      await pump(tester);
      final chart = find.byKey(const ValueKey('precio-chart'));
      tester.semantics.decrease(
        find.semantics.byLabel(RegExp('Tomate milano: de')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Tomate milano · hace 1 semana'), findsOneWidget);
      expect(chart, findsOneWidget);
      handle.dispose();
    });

    testWidgets(
      'the line draws itself, and is complete at once without animations',
      (tester) async {
        await pump(tester, sinAnimar: true);
        expect(tester.hasRunningAnimations, isFalse);
      },
    );

    testWidgets('animates on entry when motion is allowed', (tester) async {
      tester.view.physicalSize = const Size(360, 3000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({});
      final settings = SettingsCubit(
        SettingsStore(await SharedPreferences.getInstance()),
      );
      await settings.load();
      final api = FakeMercadoApi()..onBoletin = () async => _boletin();
      await tester.pumpWidget(
        miradorTestApp(
          settings: settings,
          speaker: FakeSpeaker(),
          features: fakeFeatures(
            mercado: api,
            now: () => DateTime(2026, 11, 30, 15),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('tab-Mercado')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.hasRunningAnimations, isTrue);
      await tester.pumpAndSettle();
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('tapping a row picks that product; share still works', (
      tester,
    ) async {
      await pump(tester);
      await tester.tap(find.text('Papa pastusa').last);
      await tester.pumpAndSettle();
      expect(cifra(tester), r'$950');
      expect(
        find.byTooltip('Compartir el precio de Papa pastusa'),
        findsOneWidget,
      );
    });

    testWidgets('the screen fits 360 dp wide at text scale 2.0', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 4000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({});
      final settings = SettingsCubit(
        SettingsStore(await SharedPreferences.getInstance()),
      );
      await settings.load();
      final api = FakeMercadoApi()..onBoletin = () async => _boletin();
      final cubit = MercadoCubit(api, () => DateTime(2026, 11, 30, 15));
      addTearDown(cubit.close);
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(360, 4000),
            textScaler: TextScaler.linear(2),
          ),
          child: MaterialApp(
            theme: MiradorTheme.light,
            home: MultiBlocProvider(
              providers: [
                BlocProvider.value(value: settings),
                BlocProvider.value(value: cubit),
                BlocProvider(create: (_) => ReadAloudCubit(FakeSpeaker())),
              ],
              child: const Scaffold(body: MercadoScreen()),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byKey(const ValueKey('precio-grande')), findsOneWidget);
      expect(find.byKey(const ValueKey('precio-chart')), findsOneWidget);
    });
  });
}
