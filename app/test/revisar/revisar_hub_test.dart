import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mirador/src/clinicas/clinicas_copy.dart';
import 'package:mirador/src/obras/obras_copy.dart';
import 'package:mirador/src/quejas/mis_quejas.dart';
import 'package:mirador/src/quejas/queja_tema.dart';
import 'package:mirador/src/settings/settings_cubit.dart';
import 'package:mirador/src/settings/settings_store.dart';
import 'package:mirador/src/ui/mirador_header.dart';
import 'package:mirador/src/ui/mirador_segmented_control.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../quejas/mis_quejas_fakes.dart';
import '../shell/fakes.dart';
import '../support/mirador_test_app.dart';

void main() {
  Future<void> pumpHub(WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    final settings = SettingsCubit(
      SettingsStore(await SharedPreferences.getInstance()),
    );
    await settings.load();
    await tester.pumpWidget(
      miradorTestApp(settings: settings, speaker: FakeSpeaker()),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('tab-Revisar')));
    await tester.pumpAndSettle();
  }

  testWidgets('the hub has the Revisar header and a 44 px pill control', (
    tester,
  ) async {
    await pumpHub(tester);
    final header = tester.widget<MiradorHeader>(find.byType(MiradorHeader));
    expect(header.title, 'Revisar');
    expect(header.subtitle, 'Antes de confiar o de pagar');
    final control = tester.widget<MiradorSegmentedControl>(
      find.byType(MiradorSegmentedControl),
    );
    expect(control.labels, [
      'Empresa',
      'Medicina',
      'Clínica',
      'Obra',
      'Quejas',
    ]);
    expect(control.selectedIndex, 0);
    expect(tester.getSize(find.byType(MiradorSegmentedControl)).height, 44);
    expect(find.byType(CkChip), findsNothing);
  });

  testWidgets('choosing a pill shows its screen and marks it selected', (
    tester,
  ) async {
    await pumpHub(tester);
    await tester.tap(find.text('Clínica'));
    await tester.pumpAndSettle();
    expect(find.text(clinicasTitle), findsOneWidget);
    expect(
      tester
          .widget<MiradorSegmentedControl>(find.byType(MiradorSegmentedControl))
          .selectedIndex,
      2,
    );
    await tester.tap(find.text('Obra'));
    await tester.pumpAndSettle();
    expect(find.text(obrasTitle), findsOneWidget);
    expect(find.text(clinicasTitle), findsNothing);
    expect(
      tester
          .widget<MiradorSegmentedControl>(find.byType(MiradorSegmentedControl))
          .selectedIndex,
      3,
    );
    await tester.tap(find.text('Medicina'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<MiradorSegmentedControl>(find.byType(MiradorSegmentedControl))
          .selectedIndex,
      1,
    );
    await tester.tap(find.text('Empresa'));
    await tester.pumpAndSettle();
    expect(find.text('¿Es legal esta empresa?'), findsOneWidget);
  });

  testWidgets('Quejas is in the same place: one title, no second big title', (
    tester,
  ) async {
    await pumpHub(tester);
    await tester.tap(find.text('Quejas'));
    await tester.pumpAndSettle();
    expect(find.byType(MiradorHeader), findsOneWidget);
    expect(
      tester.widget<MiradorHeader>(find.byType(MiradorHeader)).title,
      'Revisar',
    );
    expect(find.byType(MiradorSegmentedControl), findsOneWidget);
    expect(find.text('Escribir una queja nueva'), findsOneWidget);
  });

  testWidgets('with Letra grande the five modes wrap, none hidden, 44 px', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'mirador.text_size': 'max'});
    final settings = SettingsCubit(
      SettingsStore(await SharedPreferences.getInstance()),
    );
    await settings.load();
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final enviadas = MemoryMisQuejasStore([
      QuejaEnviada(
        id: 1,
        tema: QuejaTema.salud,
        radicacion: DateTime(2026, 11, 13),
        entidad: 'Sanitas',
      ),
      QuejaEnviada(
        id: 2,
        tema: QuejaTema.banco,
        radicacion: DateTime(2026, 10, 1),
        respondida: DateTime(2026, 10, 20),
      ),
    ]);
    await tester.pumpWidget(
      miradorTestApp(
        settings: settings,
        speaker: FakeSpeaker(),
        features: fakeFeatures(
          enviadas: enviadas,
          now: () => DateTime(2026, 12, 2, 10),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('tab-Revisar')));
    await tester.pumpAndSettle();
    expect(find.byType(MiradorSegmentedControl), findsNothing);
    for (final label in ['Empresa', 'Medicina', 'Clínica', 'Obra', 'Quejas']) {
      final pill = find.bySemanticsLabel(label);
      expect(pill, findsOneWidget, reason: label);
      expect(tester.getSize(pill).height, greaterThanOrEqualTo(44));
      expect(tester.getRect(pill).right, lessThanOrEqualTo(360));
    }
    await tester.tap(find.bySemanticsLabel('Quejas'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.scrollUntilVisible(
      find.text('Escribir una queja nueva'),
      200,
      scrollable: find
          .descendant(
            of: find.byKey(const ValueKey('screen-quejas')),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(tester.takeException(), isNull);
  });
}
