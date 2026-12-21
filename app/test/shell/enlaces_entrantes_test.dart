import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mirador/src/empresas/empresa_models.dart';
import 'package:mirador/src/revisar/revisar_mode_cubit.dart';
import 'package:mirador/src/settings/settings_cubit.dart';
import 'package:mirador/src/settings/settings_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../empresas/fake_empresas_api.dart';
import '../mercado/fake_mercado_api.dart';
import '../obras/fakes.dart';
import '../support/mirador_test_app.dart';
import 'fakes.dart';

void main() {
  late FakeObrasApi obras;
  late FakeEmpresasApi empresas;
  late FakeMercadoApi mercado;

  setUp(() {
    obras = FakeObrasApi();
    empresas = FakeEmpresasApi();
    mercado = FakeMercadoApi()
      ..onBoletin = () async => boletinDel('2026-11-27');
  });

  Future<void> pumpApp(WidgetTester tester, {String? initialRoute}) async {
    tester.view.physicalSize = const Size(720, 1600);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final settings = SettingsCubit(
      SettingsStore(await SharedPreferences.getInstance()),
    );
    await settings.load();
    await tester.pumpWidget(
      miradorTestApp(
        settings: settings,
        speaker: FakeSpeaker(),
        features: fakeFeatures(
          obras: obras,
          empresas: empresas,
          mercado: mercado,
          now: () => DateTime(2026, 11, 28, 9),
        ),
        initialRoute: initialRoute,
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> open(WidgetTester tester, String link) async {
    final handled = await tester.binding.handlePushRoute(link);
    expect(handled, isTrue);
    await tester.pumpAndSettle();
  }

  RevisarMode mode(WidgetTester tester) => BlocProvider.of<RevisarModeCubit>(
    tester.element(find.byKey(const ValueKey('screen-revisar'))),
  ).state;

  testWidgets('a shared work opens Revisar on that work', (tester) async {
    obras.onRefrescar = (_) async => [puente];
    await pumpApp(tester);

    await open(tester, 'https://api-mirador.cerkya.com/ver/obra/CO1.PCCNTR.1');

    expect(find.byKey(const ValueKey('screen-revisar')), findsOneWidget);
    expect(mode(tester), RevisarMode.obra);
    expect(obras.refrescadas, [
      ['CO1.PCCNTR.1'],
    ]);
    await tester.scrollUntilVisible(
      find.text(puente.objeto),
      200,
      scrollable: find
          .descendant(
            of: find.byKey(const ValueKey('screen-revisar')),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(find.text(puente.objeto), findsOneWidget);
  });

  testWidgets('a shared company opens its check', (tester) async {
    empresas.onBuscar = (_) async => [bancolombia];
    empresas.onVerificar = (_) async => verificacionDe(Veredicto.sfc);
    await pumpApp(tester);

    await open(tester, 'mirador://abrir/ver/empresa/890903938');

    expect(mode(tester), RevisarMode.empresa);
    expect(empresas.searches, ['890903938']);
    expect(empresas.verifications, ['890903938']);
    expect(
      find.text('Es una entidad vigilada por la Superfinanciera'),
      findsOneWidget,
    );
  });

  testWidgets('a shared town summary searches that town', (tester) async {
    obras.onPlata = (_) async => plataIbague;
    await pumpApp(tester);

    await open(
      tester,
      'https://api-mirador.cerkya.com/ver/plata/Ibagu%C3%A9/2026',
    );

    expect(mode(tester), RevisarMode.obra);
    expect(obras.buscadas, [('Ibagué', '')]);
    expect(obras.platas, ['Ibagué']);
  });

  testWidgets('a shared bulletin opens Mercado', (tester) async {
    await pumpApp(tester);

    await open(tester, 'https://api-mirador.cerkya.com/ver/precios/2026-11-27');

    expect(find.byKey(const ValueKey('screen-mercado')), findsOneWidget);
    expect(find.text('Buscar un producto'), findsOneWidget);
  });

  testWidgets('the link that started the app opens its screen', (tester) async {
    obras.onRefrescar = (_) async => [puente];
    await pumpApp(
      tester,
      initialRoute: 'https://api-mirador.cerkya.com/ver/obra/CO1.PCCNTR.1',
    );

    expect(find.byKey(const ValueKey('screen-revisar')), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text(puente.objeto),
      200,
      scrollable: find
          .descendant(
            of: find.byKey(const ValueKey('screen-revisar')),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(find.text(puente.objeto), findsOneWidget);
  });

  testWidgets('an unknown link leaves the app where it was', (tester) async {
    await pumpApp(tester, initialRoute: '/ver/otra/cosa');
    expect(find.byKey(const ValueKey('screen-hoy')), findsOneWidget);

    await open(tester, 'https://api-mirador.cerkya.com/ver/empresa/1020304050');

    expect(tester.takeException(), isNull);
    expect(find.byKey(const ValueKey('screen-hoy')), findsOneWidget);
    expect(empresas.searches, isEmpty);
  });
}
