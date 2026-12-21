import 'package:core/core.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mirador/src/empresas/empresa_models.dart';
import 'package:mirador/src/settings/settings_cubit.dart';
import 'package:mirador/src/settings/settings_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../clinicas/fakes.dart';
import '../empresas/fake_empresas_api.dart';
import '../medicinas/fixtures.dart';
import '../shell/fakes.dart';
import '../support/mirador_test_app.dart';
import 'fakes.dart';

void main() {
  late RecordingSdk sdk;
  late FakeEmpresasApi empresas;
  late FakeClinicasApi clinicas;

  Future<void> pump(WidgetTester tester, {required bool granted}) async {
    tester.view.physicalSize = const Size(720, 3200);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final settings = SettingsCubit(
      SettingsStore(await SharedPreferences.getInstance()),
    );
    await settings.load();
    sdk = RecordingSdk();
    final analytics = ConsentGatedAnalyticsService(sdk, MemoryPrefs());
    await analytics.init();
    if (granted) await analytics.grant();
    await tester.pumpWidget(
      miradorTestApp(
        settings: settings,
        speaker: FakeSpeaker(),
        analytics: analytics,
        features: fakeFeatures(
          empresas: empresas,
          clinicas: clinicas,
          medicinas: FakeMedicinaCatalog(storedIndex: sampleIndex()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('tab-Revisar')));
    await tester.pumpAndSettle();
  }

  Future<void> reveal(WidgetTester tester, Finder target) async {
    await tester.scrollUntilVisible(
      target,
      200,
      scrollable: find
          .descendant(
            of: find.byKey(const ValueKey('screen-revisar')),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.pumpAndSettle();
  }

  Future<void> answer(WidgetTester tester, String label) async {
    final button = find.widgetWithText(CkButton, label);
    await reveal(tester, button);
    await tester.tap(button);
    await tester.pumpAndSettle();
  }

  Future<void> revisarEmpresa(WidgetTester tester) async {
    await tester.enterText(find.byType(TextField), 'bancolombia');
    await tester.pump();
    await tester.tap(find.widgetWithText(CkButton, 'Revisar'));
    await tester.pumpAndSettle();
  }

  setUp(() {
    empresas = FakeEmpresasApi()
      ..onBuscar = ((_) async => [bancolombia])
      ..onVerificar = ((_) async => verificacionDe(Veredicto.sfc));
    clinicas = FakeClinicasApi()
      ..onBuscar = ((_, _) async => busqueda([sanRafael]));
  });

  testWidgets('empresa: the row is under the verdict and one tap records it', (
    tester,
  ) async {
    await pump(tester, granted: true);
    expect(find.text('¿Te sirvió?'), findsNothing);
    await revisarEmpresa(tester);
    expect(find.text('¿Te sirvió?'), findsOneWidget);
    await answer(tester, 'Sí');
    expect(sdk.events.where((e) => e.$1 == 'te_sirvio').single.$2, {
      'pantalla': 'empresa',
      'respuesta': 'si',
    });
    expect(find.text('Gracias por contarnos.'), findsOneWidget);
  });

  testWidgets('empresa: a new check asks again', (tester) async {
    await pump(tester, granted: true);
    await revisarEmpresa(tester);
    await answer(tester, 'No');
    await tester.ensureVisible(find.text('Revisar otra empresa'));
    await tester.tap(find.text('Revisar otra empresa'));
    await tester.pumpAndSettle();
    await revisarEmpresa(tester);
    expect(find.text('¿Te sirvió?'), findsOneWidget);
    expect(find.text('Gracias por contarnos.'), findsNothing);
  });

  testWidgets('empresa: nothing shows while analytics is off', (tester) async {
    await pump(tester, granted: false);
    await revisarEmpresa(tester);
    expect(find.text('Todo en orden'), findsOneWidget);
    expect(find.text('¿Te sirvió?'), findsNothing);
    expect(sdk.events, isEmpty);
  });

  testWidgets('empresa: the candidate list has no row', (tester) async {
    empresas.onBuscar = (_) async => [bancolombia, otraEmpresa];
    await pump(tester, granted: true);
    await revisarEmpresa(tester);
    expect(find.text('BANCOLOMBIA SEGUROS'), findsOneWidget);
    expect(find.text('¿Te sirvió?'), findsNothing);
  });

  testWidgets('medicina: the verdict carries the row', (tester) async {
    await pump(tester, granted: true);
    await tester.tap(find.text('Medicina'));
    await tester.pumpAndSettle();
    expect(find.text('¿Te sirvió?'), findsNothing);
    await tester.enterText(find.byType(TextField), 'losartán');
    await tester.pump();
    await reveal(tester, find.widgetWithText(CkButton, 'Revisar'));
    await tester.tap(find.widgetWithText(CkButton, 'Revisar'));
    await tester.pumpAndSettle();
    await answer(tester, 'Sí');
    expect(find.text('Gracias por contarnos.'), findsOneWidget);
    expect(sdk.events.where((e) => e.$1 == 'te_sirvio').single.$2, {
      'pantalla': 'medicina',
      'respuesta': 'si',
    });
  });

  testWidgets('clinica: the found result carries the row', (tester) async {
    await pump(tester, granted: true);
    await tester.tap(find.text('Clínica'));
    await tester.pumpAndSettle();
    expect(find.text('¿Te sirvió?'), findsNothing);
    await tester.enterText(find.byType(TextField).at(0), 'san rafael');
    await reveal(tester, find.text('Revisar en el REPS'));
    await tester.tap(find.text('Revisar en el REPS'));
    await tester.pumpAndSettle();
    await answer(tester, 'No');
    expect(find.text('Gracias por contarnos.'), findsOneWidget);
    expect(sdk.events.where((e) => e.$1 == 'te_sirvio').single.$2, {
      'pantalla': 'clinica',
      'respuesta': 'no',
    });
  });
}
