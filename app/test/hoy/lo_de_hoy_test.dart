import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mirador/src/medicinas/recordatorios.dart';
import 'package:mirador/src/mercado/mercado_api.dart';
import 'package:mirador/src/quejas/mis_quejas.dart';
import 'package:mirador/src/quejas/queja_tema.dart';
import 'package:mirador/src/settings/settings_cubit.dart';
import 'package:mirador/src/settings/settings_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../medicinas/fixtures.dart';
import '../mercado/fake_mercado_api.dart';
import '../paraderos/fakes.dart' show FakeDeviceLocation;
import '../quejas/mis_quejas_fakes.dart';
import '../shell/fakes.dart';
import '../support/mirador_test_app.dart';
import 'hoy_harness.dart' show reveal;

final _queja = QuejaEnviada(
  id: 1,
  tema: QuejaTema.salud,
  radicacion: DateTime(2026, 11, 20),
  entidad: 'Sanitas',
);

void main() {
  Future<void> pumpHoy(
    WidgetTester tester, {
    List<QuejaEnviada> quejas = const [],
    List<Recordatorio> recordatorios = const [],
    FakeMercadoApi? mercado,
    FakeSipsaApi? sipsa,
    Map<String, Object> saved = const {},
  }) async {
    tester.view.physicalSize = const Size(720, 1800);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues(saved);
    final settings = SettingsCubit(
      SettingsStore(await SharedPreferences.getInstance()),
    );
    await settings.load();
    await tester.pumpWidget(
      miradorTestApp(
        settings: settings,
        speaker: FakeSpeaker(),
        features: fakeFeatures(
          enviadas: MemoryMisQuejasStore(quejas),
          recordatorios: MemoryRecordatoriosStore(recordatorios),
          location: FakeDeviceLocation(),
          mercado: mercado,
          sipsa: sipsa,
          now: () => DateTime(2026, 12, 1, 9),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('Lo de hoy reads well when empty', (tester) async {
    await pumpHoy(tester);
    expect(find.text('Martes 1 de diciembre'), findsOneWidget);
    final card = find.byKey(const ValueKey('lo-de-hoy'));
    await reveal(tester, card);
    expect(card, findsOneWidget);
    expect(
      find.descendant(of: card, matching: find.text('Lo de hoy')),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: card,
        matching: find.textContaining('Nada pendiente'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('Lo de hoy lists quejas waiting and medicine reminders', (
    tester,
  ) async {
    await pumpHoy(
      tester,
      quejas: [_queja],
      recordatorios: const [
        Recordatorio(
          id: 1,
          medicina: 'Acetaminofén',
          horas: [HoraDelDia(20, 0)],
        ),
      ],
    );
    final card = find.byKey(const ValueKey('lo-de-hoy'));
    await reveal(tester, card);
    expect(
      find.descendant(
        of: card,
        matching: find.text('Sanitas debe responderte'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(of: card, matching: find.text('Toma Acetaminofén')),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: card,
        matching: find.textContaining('Nada pendiente'),
      ),
      findsNothing,
    );
  });

  testWidgets('Mercado shows the price that moved with a text tag', (
    tester,
  ) async {
    final api = FakeMercadoApi();
    api.onBoletin = () async => boletinDel('2026-12-01');
    await pumpHoy(tester, mercado: api);
    final row = find.byKey(const ValueKey('hoy-mercado'));
    await reveal(tester, row);
    expect(
      find.descendant(of: row, matching: find.textContaining('▼ Bajó')),
      findsOneWidget,
    );
  });

  testWidgets('Mercado is hidden when there is no bulletin', (tester) async {
    await pumpHoy(tester);
    expect(find.byKey(const ValueKey('hoy-mercado')), findsNothing);
  });

  group('Mercado follows the town chosen in Ajustes', () {
    const tunja = {
      'mirador.municipio': ['15001', 'Tunja', 'Boyacá', 'Tunja'],
    };
    const duitama = {
      'mirador.municipio': ['15238', 'Duitama', 'Boyacá', 'Duitama'],
    };

    FakeSipsaApi sipsaDeEjemplo() => FakeSipsaApi()
      ..onMercados = (() async => mercadosSipsa)
      ..onPrecios = ((codigo) async =>
          preciosSipsa(codigo, ['Tunja, Complejo de Servicios del Sur']));

    testWidgets('a town with a market shows its SIPSA price per kilo', (
      tester,
    ) async {
      final sipsa = sipsaDeEjemplo();
      await pumpHoy(tester, sipsa: sipsa, saved: tunja);
      final row = find.byKey(const ValueKey('hoy-mercado'));
      await reveal(tester, row);
      expect(sipsa.pedidos, ['15001']);
      expect(
        find.descendant(of: row, matching: find.text('Cebolla junca')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: row,
          matching: find.text('\$1.350 el kilo en Tunja · DANE - SIPSA'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: row, matching: find.textContaining('Bajó')),
        findsNothing,
      );
    });

    testWidgets('a town without a market names the nearest market town', (
      tester,
    ) async {
      final sipsa = sipsaDeEjemplo();
      await pumpHoy(tester, sipsa: sipsa, saved: duitama);
      final row = find.byKey(const ValueKey('hoy-mercado'));
      await reveal(tester, row);
      expect(sipsa.pedidos, ['15001']);
      expect(
        find.descendant(
          of: row,
          matching: find.text('\$1.350 el kilo en Tunja · DANE - SIPSA'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('Bogotá keeps the Corabastos row and asks SIPSA nothing', (
      tester,
    ) async {
      final api = FakeMercadoApi();
      api.onBoletin = () async => boletinDel('2026-12-01');
      final sipsa = sipsaDeEjemplo();
      await pumpHoy(tester, mercado: api, sipsa: sipsa);
      final row = find.byKey(const ValueKey('hoy-mercado'));
      await reveal(tester, row);
      expect(
        find.descendant(of: row, matching: find.textContaining('▼ Bajó')),
        findsOneWidget,
      );
      expect(sipsa.pedidos, isEmpty);
      expect(sipsa.mercadosCalls, 0);
    });

    testWidgets('a town with no recent SIPSA prices hides the row', (
      tester,
    ) async {
      final sipsa = FakeSipsaApi()..onMercados = () async => mercadosSipsa;
      await pumpHoy(tester, sipsa: sipsa, saved: tunja);
      expect(find.byKey(const ValueKey('hoy-mercado')), findsNothing);
    });

    testWidgets('a SIPSA failure offers to try again', (tester) async {
      final sipsa = FakeSipsaApi()
        ..onMercados = (() async => throw const MercadoServerError());
      await pumpHoy(tester, sipsa: sipsa, saved: tunja);
      final row = find.byKey(const ValueKey('hoy-mercado'));
      await reveal(tester, row);
      expect(
        find.descendant(of: row, matching: find.text('Intentar otra vez')),
        findsOneWidget,
      );
      sipsa.onMercados = () async => mercadosSipsa;
      sipsa.onPrecios = (codigo) async =>
          preciosSipsa(codigo, ['Tunja, Complejo de Servicios del Sur']);
      await tester.tap(row);
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: row,
          matching: find.text('\$1.350 el kilo en Tunja · DANE - SIPSA'),
        ),
        findsOneWidget,
      );
    });
  });
}
