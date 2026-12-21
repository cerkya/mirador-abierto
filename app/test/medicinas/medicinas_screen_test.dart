import 'dart:async';
import 'dart:io';

import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mirador/src/medicinas/aviso_medico.dart';
import 'package:mirador/src/medicinas/medicina_catalog.dart';
import 'package:mirador/src/medicinas/medicinas_state.dart';
import 'package:mirador/src/medicinas/recordatorios.dart';
import 'package:mirador/src/medicinas/recordatorios_cubit.dart';
import 'package:mirador/src/medicinas/registro_ocr.dart';
import 'package:mirador/src/settings/settings_cubit.dart';
import 'package:mirador/src/settings/settings_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../shell/fakes.dart';
import '../support/mirador_test_app.dart';
import 'fixtures.dart';

void main() {
  late FakeMedicinaCatalog catalog;
  late FakeAvisador avisador;
  late MemoryRecordatoriosStore recordatorios;
  late FakeLectorDeCaja lector;
  late FakeSpeaker speaker;
  var fontsLoaded = false;

  Future<void> loadFonts(WidgetTester tester) async {
    if (fontsLoaded) return;
    await tester.runAsync(() async {
      final loader = FontLoader('Geist');
      for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
        final bytes = File('assets/fonts/Geist-$weight.ttf').readAsBytesSync();
        loader.addFont(Future.value(ByteData.sublistView(bytes)));
      }
      await loader.load();
    });
    fontsLoaded = true;
  }

  Future<void> pumpMedicina(
    WidgetTester tester, {
    Map<String, Object> saved = const {},
  }) async {
    await loadFonts(tester);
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
        features: fakeFeatures(
          medicinas: catalog,
          avisador: avisador,
          recordatorios: recordatorios,
          lector: lector,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('tab-Revisar')));
    await tester.pumpAndSettle();
  }

  Future<void> pumpMedicinaPending(WidgetTester tester) async {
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
          medicinas: catalog,
          avisador: avisador,
          recordatorios: recordatorios,
          lector: lector,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('tab-Revisar')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Medicina'));
    await tester.pump();
    await tester.pump();
  }

  Future<void> openMedicina(WidgetTester tester) async {
    await tester.tap(find.text('Medicina'));
    await tester.pumpAndSettle();
  }

  Future<void> reveal(WidgetTester tester, Finder target) =>
      tester.scrollUntilVisible(
        target,
        200,
        scrollable: find
            .descendant(
              of: find.byKey(const ValueKey('screen-revisar')),
              matching: find.byType(Scrollable),
            )
            .first,
      );

  Future<void> search(WidgetTester tester, String q) async {
    await reveal(tester, find.byType(TextField));
    await tester.enterText(find.byType(TextField), q);
    await tester.pump();
    await reveal(tester, find.widgetWithText(CkButton, 'Revisar'));
    await tester.tap(find.widgetWithText(CkButton, 'Revisar'));
    await tester.pumpAndSettle();
  }

  setUp(() {
    catalog = FakeMedicinaCatalog(storedIndex: sampleIndex());
    avisador = FakeAvisador();
    recordatorios = MemoryRecordatoriosStore();
    lector = FakeLectorDeCaja();
  });

  group('reminders', () {
    Future<void> tapText(WidgetTester tester, String label) async {
      final target = find.text(label);
      await reveal(tester, target);
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    testWidgets('a verdict sets a daily reminder that the form then lists', (
      tester,
    ) async {
      await pumpMedicina(tester);
      await openMedicina(tester);
      await search(tester, 'losartan');
      await tapText(tester, 'Recordarme tomarla');
      expect(find.text(recordatoriosPrivacidad), findsOneWidget);
      await tapText(tester, '8:00 a. m.');
      await tapText(tester, '8:00 p. m.');
      await tapText(tester, 'Guardar recordatorio');

      expect(avisador.programados.single.horas, const [
        HoraDelDia(8, 0),
        HoraDelDia(20, 0),
      ]);
      expect(
        find.text('Listo. Te avisamos todos los días: 8:00 a. m. y 8:00 p. m.'),
        findsOneWidget,
      );
      expect(
        recordatorios.items.single.medicina,
        'LOSARTÁN POTÁSICO 50 MG TABLETAS',
      );

      await tapText(tester, 'Revisar otra medicina');
      expect(find.text('Tus recordatorios'), findsOneWidget);
      expect(find.text(avisoMedicoText, skipOffstage: false), findsOneWidget);
      expect(find.text('8:00 a. m. y 8:00 p. m.'), findsOneWidget);

      await reveal(tester, find.text('Quitar recordatorio'));
      await Scrollable.ensureVisible(
        tester.element(find.text('Quitar recordatorio')),
        alignment: 0.5,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Quitar recordatorio'));
      await tester.pumpAndSettle();
      expect(find.text('Tus recordatorios'), findsNothing);
      expect(recordatorios.items, isEmpty);
      expect(avisador.cancelados, hasLength(1));
    });

    testWidgets('the time chips are 44 px pills that mark the chosen ones', (
      tester,
    ) async {
      await pumpMedicina(tester);
      await openMedicina(tester);
      await search(tester, 'losartan');
      await tapText(tester, 'Recordarme tomarla');
      final chip = find.byKey(const ValueKey('hora-8:00 a. m.'));
      expect(tester.getSize(chip).height, greaterThanOrEqualTo(44));
      expect(
        tester.getSemantics(chip),
        isSemantics(
          label: '8:00 a. m.',
          isButton: true,
          isSelected: false,
          hasTapAction: true,
        ),
      );
      await tapText(tester, '8:00 a. m.');
      expect(
        tester.getSemantics(chip),
        isSemantics(
          label: '8:00 a. m.',
          isButton: true,
          isSelected: true,
          hasTapAction: true,
        ),
      );
    });

    testWidgets('without notification permission it says how to allow it', (
      tester,
    ) async {
      avisador.permiso = false;
      await pumpMedicina(tester);
      await openMedicina(tester);
      await search(tester, 'losartan');
      await tapText(tester, 'Recordarme tomarla');
      await tapText(tester, '6:00 a. m.');
      await tapText(tester, 'Guardar recordatorio');
      expect(find.text(recordatorioSinPermisoMessage), findsOneWidget);
      expect(recordatorios.items, isEmpty);
    });

    testWidgets('without exact alarms it offers to turn them on', (
      tester,
    ) async {
      avisador
        ..exacta = false
        ..concedeExacta = true;
      await pumpMedicina(tester);
      await openMedicina(tester);
      await search(tester, 'losartan');
      await tapText(tester, 'Recordarme tomarla');
      await tapText(tester, '6:00 a. m.');
      await tapText(tester, 'Guardar recordatorio');
      expect(find.text(recordatorioInexactoMessage), findsOneWidget);
      await tapText(tester, 'Activar hora exacta');
      expect(find.text(recordatorioInexactoMessage), findsNothing);
      expect(avisador.programados, hasLength(2));
    });
  });

  group('scanning the box', () {
    Future<void> scan(WidgetTester tester) async {
      await reveal(tester, find.widgetWithText(CkButton, 'Escanear la caja'));
      await tester.tap(find.widgetWithText(CkButton, 'Escanear la caja'));
      await tester.pumpAndSettle();
    }

    testWidgets(
      'the form offers the scan and says the photo stays on the phone',
      (tester) async {
        await pumpMedicina(tester);
        await openMedicina(tester);
        expect(
          find.widgetWithText(CkButton, 'Escanear la caja'),
          findsOneWidget,
        );
        expect(
          find.text(
            'Toma una foto de donde dice INVIMA. La foto se lee en tu celular '
            'y se borra enseguida.',
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets('a registro on the photo shows its verdict', (tester) async {
      lector.result = const LecturaLeida('Reg. San. INVIMA 2019M-0012345-R1');
      await pumpMedicina(tester);
      await openMedicina(tester);
      await scan(tester);
      expect(lector.calls, 1);
      expect(find.text('Registro INVIMA vigente'), findsOneWidget);
      expect(find.textContaining('LOSARTÁN POTÁSICO'), findsWidgets);
    });

    testWidgets('a photo with no registro keeps the form with advice', (
      tester,
    ) async {
      lector.result = const LecturaLeida('50 mg');
      await pumpMedicina(tester);
      await openMedicina(tester);
      await scan(tester);
      expect(find.text(medicinasScanNothingMessage), findsOneWidget);
      expect(find.byType(TextField), findsOneWidget);
    });
  });

  testWidgets('Revisar offers the company check and the medicine check', (
    tester,
  ) async {
    await pumpMedicina(tester);
    expect(find.byKey(const ValueKey('screen-revisar')), findsOneWidget);
    expect(find.text('Antes de confiar o de pagar'), findsOneWidget);
    expect(find.text('Empresa'), findsOneWidget);
    expect(find.text('Medicina'), findsOneWidget);
    expect(find.text('¿Es legal esta empresa?'), findsOneWidget);
    expect(find.text('Revisar una medicina'), findsNothing);
    expect(catalog.storedCalls, 0);
  });

  testWidgets('choosing Medicina shows its form and loads the catalog', (
    tester,
  ) async {
    await pumpMedicina(tester);
    await openMedicina(tester);
    expect(find.byKey(const ValueKey('screen-revisar')), findsOneWidget);
    expect(find.text('Revisar una medicina'), findsOneWidget);
    expect(find.text('¿Es legal esta empresa?'), findsNothing);
    expect(find.text('Nombre o registro sanitario'), findsOneWidget);
    expect(find.textContaining('número de registro'), findsWidgets);
    expect(
      tester
          .widget<CkButton>(find.widgetWithText(CkButton, 'Revisar'))
          .onPressed,
      isNull,
    );
    expect(catalog.storedCalls, 1);
  });

  testWidgets('going back to Empresa shows the company form again', (
    tester,
  ) async {
    await pumpMedicina(tester);
    await openMedicina(tester);
    await tester.tap(find.text('Empresa'));
    await tester.pumpAndSettle();
    expect(find.text('¿Es legal esta empresa?'), findsOneWidget);
    expect(find.text('Nombre o NIT'), findsOneWidget);
  });

  group('verdicts', () {
    testWidgets('vigente', (tester) async {
      await pumpMedicina(tester);
      await openMedicina(tester);
      await search(tester, 'losartán');
      expect(find.text('LOSARTÁN POTÁSICO 50 MG TABLETAS'), findsOneWidget);
      expect(find.text('Todo en orden'), findsOneWidget);
      expect(find.text('Registro INVIMA vigente'), findsOneWidget);
      expect(find.text('Vence en 12 de marzo de 2097.'), findsOneWidget);
      expect(find.text('LABORATORIOS GENFAR S.A.'), findsOneWidget);
      await reveal(tester, find.text(avisoMedicoText));
      expect(find.text(avisoMedicoText), findsOneWidget);
      await reveal(
        tester,
        find.textContaining('Cómo tomarla te lo dice tu médico'),
      );
      expect(
        find.textContaining('Cómo tomarla te lo dice tu médico'),
        findsOneWidget,
      );
      await reveal(
        tester,
        find.widgetWithText(CkButton, 'Revisar otra medicina'),
      );
      expect(
        find.widgetWithText(CkButton, 'Revisar otra medicina'),
        findsOneWidget,
      );
    });

    testWidgets('vencido', (tester) async {
      await pumpMedicina(tester);
      await openMedicina(tester);
      await search(tester, 'cafiaspirina');
      expect(find.text('Ten cuidado'), findsOneWidget);
      expect(find.text('Su registro INVIMA no está vigente'), findsOneWidget);
      expect(
        find.text(
          'Venció el 1 de mayo de 2023. Habla con tu farmacéutico antes de usarlo.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('otro', (tester) async {
      await pumpMedicina(tester);
      await openMedicina(tester);
      await search(tester, '2015M-0003333');
      expect(find.text('Su registro INVIMA no está vigente'), findsOneWidget);
      expect(
        find.text(
          'El INVIMA no lo tiene como vigente. Habla con tu farmacéutico antes de usarlo.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('not found', (tester) async {
      await pumpMedicina(tester);
      await openMedicina(tester);
      await search(tester, 'zzzz');
      expect(find.text('Revisa el nombre'), findsOneWidget);
      expect(find.text('No encontramos este registro'), findsOneWidget);
      expect(
        find.text(
          'No encontramos “zzzz” en la lista del INVIMA. ¿Está bien escrito? '
          'Prueba con otro nombre o con el número de registro.',
        ),
        findsOneWidget,
      );
      await tester.tap(find.widgetWithText(CkButton, 'Buscar otra vez'));
      await tester.pumpAndSettle();
      expect(find.text('Nombre o registro sanitario'), findsOneWidget);
    });
  });

  testWidgets('several matches list candidates to pick from', (tester) async {
    catalog = FakeMedicinaCatalog(
      storedIndex: sampleIndex(
        items: [
          losartanJson,
          {
            ...losartanJson,
            'registro': 'INVIMA 2019M-9',
            'producto': 'LOSARTAN GENFAR',
          },
        ],
      ),
    );
    await pumpMedicina(tester);
    await openMedicina(tester);
    await search(tester, 'losartan');
    expect(find.text('¿Cuál es? Escoge una'), findsOneWidget);
    await tester.tap(find.text('LOSARTAN GENFAR'));
    await tester.pumpAndSettle();
    expect(find.text('Registro INVIMA vigente'), findsOneWidget);
  });

  testWidgets('Revisar otra medicina clears the form', (tester) async {
    await pumpMedicina(tester);
    await openMedicina(tester);
    await search(tester, 'losartan');
    await reveal(
      tester,
      find.widgetWithText(CkButton, 'Revisar otra medicina'),
    );
    await tester.drag(
      find.byKey(const ValueKey('screen-revisar')),
      const Offset(0, -150),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(CkButton, 'Revisar otra medicina'));
    await tester.pumpAndSettle();
    await reveal(tester, find.byType(TextField));
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      isEmpty,
    );
  });

  group('without a catalog', () {
    testWidgets('first run shows a download message while it works', (
      tester,
    ) async {
      final gate = Completer<void>();
      catalog = FakeMedicinaCatalog(
        refreshResult: CatalogUpdated(sampleIndex()),
      )..gate = gate;
      await loadFonts(tester);
      await pumpMedicinaPending(tester);
      expect(
        find.text(
          'Bajando la lista del INVIMA… un momento. Solo la primera vez.',
        ),
        findsOneWidget,
      );
      expect(find.byType(CkSkeletonBox), findsWidgets);
      gate.complete();
      await tester.pumpAndSettle();
      expect(find.text('Nombre o registro sanitario'), findsOneWidget);
    });

    testWidgets('first run offline tells the person what to do', (
      tester,
    ) async {
      catalog = FakeMedicinaCatalog(refreshResult: const CatalogUnreachable());
      await pumpMedicina(tester);
      await openMedicina(tester);
      expect(
        find.text(
          'Para revisar medicinas necesitamos bajar la lista del INVIMA una vez. '
          'Conéctate a internet e intenta otra vez.',
        ),
        findsOneWidget,
      );
      expect(find.text('Nombre o registro sanitario'), findsNothing);
      catalog.refreshResult = CatalogUpdated(sampleIndex());
      await tester.tap(find.widgetWithText(CkButton, 'Intentar otra vez'));
      await tester.pumpAndSettle();
      expect(find.text('Nombre o registro sanitario'), findsOneWidget);
    });

    testWidgets('first run with a server error says to try later', (
      tester,
    ) async {
      catalog = FakeMedicinaCatalog(refreshResult: const CatalogFailed());
      await pumpMedicina(tester);
      await openMedicina(tester);
      expect(
        find.text(
          'No pudimos bajar la lista del INVIMA ahora. Intenta en un rato.',
        ),
        findsOneWidget,
      );
    });
  });

  testWidgets('offline with a stored catalog still searches', (tester) async {
    catalog = FakeMedicinaCatalog(
      storedIndex: sampleIndex(),
      refreshResult: const CatalogUnreachable(),
    );
    await pumpMedicina(tester);
    await openMedicina(tester);
    await search(tester, 'acetaminofen');
    expect(find.text('Registro INVIMA vigente'), findsOneWidget);
  });

  group('Escuchar', () {
    testWidgets('reads the medicine form, then its verdict', (tester) async {
      await pumpMedicina(tester);
      await openMedicina(tester);
      await tester.tap(find.bySemanticsLabel('Escuchar esta pantalla'));
      await tester.pumpAndSettle();
      expect(speaker.spoken.last, 'Revisar una medicina');
      await tester.tap(find.bySemanticsLabel('Escuchar esta pantalla'));
      await search(tester, 'losartan');
      await tester.tap(find.bySemanticsLabel('Escuchar esta pantalla'));
      await tester.pumpAndSettle();
      expect(
        speaker.spoken.last,
        'Registro INVIMA vigente. Vence en 12 de marzo de 2097.',
      );
    });

    testWidgets('still reads the company check on the Empresa choice', (
      tester,
    ) async {
      await pumpMedicina(tester);
      await tester.tap(find.bySemanticsLabel('Escuchar esta pantalla'));
      await tester.pumpAndSettle();
      expect(speaker.spoken.last, '¿Es legal esta empresa?');
    });
  });

  testWidgets('at Máxima text size on a 360 dp phone nothing overflows', (
    tester,
  ) async {
    await pumpMedicina(tester, saved: {'mirador.text_size': 'max'});
    await openMedicina(tester);
    await search(tester, 'losartan');
    expect(tester.takeException(), isNull);
    await tester.scrollUntilVisible(
      find.text('Registro INVIMA vigente'),
      -200,
      scrollable: find
          .descendant(
            of: find.byKey(const ValueKey('screen-revisar')),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(tester.takeException(), isNull);
    expect(find.text('Registro INVIMA vigente'), findsOneWidget);
  });
}
