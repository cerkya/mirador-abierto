import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mirador/src/medicinas/recordatorios.dart';
import 'package:mirador/src/quejas/mis_quejas.dart';
import 'package:mirador/src/quejas/queja_tema.dart';
import 'package:mirador/src/settings/settings_cubit.dart';
import 'package:mirador/src/settings/settings_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../medicinas/fixtures.dart';
import '../quejas/mis_quejas_fakes.dart';
import '../support/mirador_test_app.dart';
import 'fakes.dart';

final _queja = QuejaEnviada(
  id: 1,
  tema: QuejaTema.salud,
  radicacion: DateTime(2026, 11, 20),
  entidad: 'Sanitas',
);

void main() {
  Future<void> openAvisos(
    WidgetTester tester, {
    List<QuejaEnviada> quejas = const [],
    List<Recordatorio> recordatorios = const [],
    DateTime? hoy,
  }) async {
    tester.view.physicalSize = const Size(720, 1800);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({
      'mirador.install_number': 'K7QP-3M9X',
    });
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
          now: () => hoy ?? DateTime(2026, 12, 1),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel(RegExp('^Avisos')));
    await tester.pumpAndSettle();
  }

  testWidgets('with nothing saved it says todo al día', (tester) async {
    await openAvisos(tester);
    expect(find.byKey(const ValueKey('avisos-al-dia')), findsOneWidget);
    expect(find.textContaining('Todo al día'), findsOneWidget);
    expect(find.byKey(const ValueKey('avisos-seccion-hoy')), findsNothing);
  });

  testWidgets('sections list reminders and quejas', (tester) async {
    await openAvisos(
      tester,
      recordatorios: const [
        Recordatorio(
          id: 1,
          medicina: 'Acetaminofén',
          horas: [HoraDelDia(20, 0)],
        ),
      ],
      quejas: [_queja],
      hoy: _queja.plazo.subtract(const Duration(days: 3)),
    );
    expect(find.byKey(const ValueKey('avisos-al-dia')), findsNothing);
    expect(find.byKey(const ValueKey('avisos-seccion-hoy')), findsOneWidget);
    expect(find.text('Toma Acetaminofén'), findsOneWidget);
    expect(find.text('Esta semana'), findsOneWidget);
    expect(find.text('Sanitas debe responderte'), findsOneWidget);
  });

  testWidgets('an overdue queja goes under Antes', (tester) async {
    await openAvisos(
      tester,
      quejas: [_queja],
      hoy: _queja.plazo.add(const Duration(days: 2)),
    );
    expect(find.text('Antes'), findsOneWidget);
    expect(find.text('Hace 2 días'), findsOneWidget);
  });

  testWidgets('the bell shows a badge label when a queja needs attention', (
    tester,
  ) async {
    await openAvisos(tester, quejas: [_queja], hoy: _queja.plazo);
    expect(find.text('Hoy se vence el plazo'), findsOneWidget);
    await tester.tap(find.byTooltip('Volver a Hoy'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('screen-avisos')), findsNothing);
    expect(find.byKey(const ValueKey('mirador-badge')), findsOneWidget);
    expect(find.byTooltip('Avisos, tienes pendientes'), findsOneWidget);
  });

  testWidgets('Qué avisos recibes links to Ajustes', (tester) async {
    await openAvisos(tester);
    expect(find.text('Qué avisos recibes'), findsOneWidget);
    await tester.ensureVisible(find.text('Elegir qué avisos recibo'));
    await tester.tap(find.text('Elegir qué avisos recibo'));
    await tester.pumpAndSettle();
    expect(find.text('Ajustes'), findsWidgets);
    expect(find.text('Pantalla'), findsOneWidget);
  });

  testWidgets('a screen reader can press the link to Ajustes', (tester) async {
    final handle = tester.ensureSemantics();
    await openAvisos(tester);
    await tester.ensureVisible(find.text('Elegir qué avisos recibo'));
    await tester.pumpAndSettle();

    tester.semantics.tap(find.semantics.byLabel('Elegir qué avisos recibo'));
    await tester.pumpAndSettle();

    expect(find.text('Pantalla'), findsOneWidget);
    handle.dispose();
  });
}
