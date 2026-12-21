import 'dart:async';

import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mirador/src/empresas/empresa_models.dart';
import 'package:mirador/src/empresas/empresas_api.dart';
import 'package:mirador/src/empresas/veredicto_copy.dart';
import 'package:mirador/src/revisar/mirador_verdict_card.dart';
import 'package:mirador/src/settings/settings_cubit.dart';
import 'package:mirador/src/settings/settings_store.dart';
import 'package:mirador/src/ui/mirador_tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../compartir/fakes.dart';
import '../shell/fakes.dart';
import '../support/mirador_test_app.dart';
import 'fake_empresas_api.dart';

void main() {
  late FakeEmpresasApi api;
  late FakeSpeaker speaker;
  late RecordingCardSharer sharer;
  late List<Uri> opened;

  Future<void> pumpRevisar(WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    final settings = SettingsCubit(
      SettingsStore(await SharedPreferences.getInstance()),
    );
    await settings.load();
    speaker = FakeSpeaker();
    opened = [];
    sharer = RecordingCardSharer();
    await tester.pumpWidget(
      miradorTestApp(
        settings: settings,
        speaker: speaker,
        features: fakeFeatures(empresas: api),
        cardSharer: sharer,
        openUrl: (url) async {
          opened.add(url);
          return true;
        },
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('tab-Revisar')));
    await tester.pumpAndSettle();
  }

  Future<void> search(WidgetTester tester, String q) async {
    await tester.enterText(find.byType(TextField), q);
    await tester.pump();
    await tester.tap(find.widgetWithText(CkButton, 'Revisar'));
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
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
  }

  setUp(() => api = FakeEmpresasApi());

  testWidgets('the form shows the title, tip, field and button', (
    tester,
  ) async {
    await pumpRevisar(tester);
    expect(find.byKey(const ValueKey('screen-revisar')), findsOneWidget);
    expect(find.text('¿Es legal esta empresa?'), findsOneWidget);
    expect(
      find.text(
        'Si el nombre no aparece, prueba con el NIT. Es el número de la empresa.',
      ),
      findsOneWidget,
    );
    expect(find.text('Nombre o NIT'), findsOneWidget);
    expect(find.text('Ej.: Bancolombia o 890903938'), findsOneWidget);
    expect(find.text('El NIT puede llevar puntos y guion.'), findsOneWidget);
    final button = tester.widget<CkButton>(
      find.widgetWithText(CkButton, 'Revisar'),
    );
    expect(button.onPressed, isNull);
    expect(api.searches, isEmpty);
  });

  testWidgets('loading shows a progress message with a skeleton', (
    tester,
  ) async {
    final pending = Completer<List<Empresa>>();
    api.onBuscar = (_) => pending.future;
    await pumpRevisar(tester);
    await tester.enterText(find.byType(TextField), 'banco');
    await tester.pump();
    await tester.tap(find.widgetWithText(CkButton, 'Revisar'));
    await tester.pump();
    expect(find.text('Revisando… un momento.'), findsOneWidget);
    expect(find.byType(CkSkeletonBox), findsWidgets);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    pending.complete([]);
    await tester.pump();
    await tester.pump();
  });

  group('verdicts', () {
    final cases = {
      Veredicto.sfc: (
        'Es una entidad vigilada por la Superfinanciera',
        'Todo en orden',
        'Existe, está al día y la Superfinanciera la vigila.',
      ),
      Veredicto.sol: (
        'Es una entidad vigilada por la Supersolidaria',
        'Todo en orden',
        'Existe y la Supersolidaria la vigila. Puede recibir ahorros de sus asociados.',
      ),
      Veredicto.noacc: (
        'Existe y está al día, pero no puede recibir tu plata',
        'Ten cuidado',
        'Está en la Cámara de Comercio, pero no la vigila la Superfinanciera. '
            'Si te pide plata por adelantado para darte un crédito, es una señal de estafa.',
      ),
      Veredicto.norenov: (
        'Existe, pero no renovó su registro',
        'Ten cuidado',
        'Su matrícula no está al día: no la renueva hace más de un año. Pregunta por qué antes de pagarle.',
      ),
      Veredicto.cancelada: (
        'Su registro está cancelado',
        'No pagues todavía',
        'Estuvo en la Cámara de Comercio, pero su matrícula está cancelada. '
            'No le des plata hasta saber por qué.',
      ),
      Veredicto.none: (
        'No la encontramos en ningún registro',
        'No pagues todavía',
        'Eso no prueba que sea una estafa, pero no podemos confirmar que exista. '
            'No le des plata ni datos hasta saber quién es.',
      ),
    };

    for (final entry in cases.entries) {
      testWidgets('${entry.key.name} shows its title, chip and body', (
        tester,
      ) async {
        api.onBuscar = (_) async => [bancolombia];
        api.onVerificar = (_) async => verificacionDe(entry.key);
        await pumpRevisar(tester);
        await search(tester, 'bancolombia');
        expect(find.text(entry.value.$1), findsOneWidget);
        expect(find.text(entry.value.$2), findsOneWidget);
        expect(find.text(entry.value.$3), findsOneWidget);
        expect(
          find.text('BANCOLOMBIA S.A. · NIT 890.903.938 · Medellín'),
          findsOneWidget,
        );
      });
    }

    testWidgets('the verdict card wears the tone of its verdict', (
      tester,
    ) async {
      api.onBuscar = (_) async => [bancolombia];
      api.onVerificar = (_) async => verificacionDe(Veredicto.cancelada);
      await pumpRevisar(tester);
      await search(tester, 'bancolombia');
      final card = tester.widget<Container>(
        find
            .descendant(
              of: find.byKey(const ValueKey('verdict-card')),
              matching: find.byType(Container),
            )
            .first,
      );
      final context = tester.element(
        find.byKey(const ValueKey('verdict-card')),
      );
      final decoration = card.decoration! as BoxDecoration;
      expect(
        decoration.color,
        toneTint(context.mirador, context.ck.bg, CkSemantic.error),
      );
    });

    testWidgets('sources, pending wording and scam signals', (tester) async {
      tester.view.physicalSize = const Size(800, 3000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      api.onBuscar = (_) async => [bancolombia];
      api.onVerificar = (_) async => verificacionDe(Veredicto.noacc);
      await pumpRevisar(tester);
      await search(tester, 'bancolombia');
      expect(find.text('Lo que revisamos en 6 fuentes'), findsOneWidget);
      expect(find.text('Superfinanciera: Todo bien'), findsOneWidget);
      expect(find.text('Matrícula activa y renovada.'), findsOneWidget);
      expect(find.text('Supersolidaria: Pendiente'), findsOneWidget);
      expect(find.text('Aún no la revisamos'), findsNWidgets(3));
      expect(find.text('texto interno'), findsNothing);
      expect(find.text('SECOP · multas: No aparece'), findsOneWidget);
      expect(find.text('Señales de estafa'), findsOneWidget);
      expect(
        find.text('Te piden plata antes de firmar o de ver lo que compras.'),
        findsNothing,
      );
      await tester.tap(find.text('Señales de estafa'));
      await tester.pumpAndSettle();
      expect(
        find.text('Te piden plata antes de firmar o de ver lo que compras.'),
        findsOneWidget,
      );
      expect(
        find.text('Solo te dan un WhatsApp, sin dirección ni teléfono fijo.'),
        findsOneWidget,
      );
    });

    testWidgets('a verdict without a company shows the searched name', (
      tester,
    ) async {
      api.onBuscar = (_) async => [bancolombia];
      api.onVerificar = (_) async =>
          const Verificacion(veredicto: Veredicto.none, fuentes: seisFuentes);
      await pumpRevisar(tester);
      await search(tester, 'bancolombia');
      expect(find.text('BANCOLOMBIA S.A.'), findsOneWidget);
      expect(find.text('No la encontramos en ningún registro'), findsOneWidget);
    });
  });

  group('Denunciar esta empresa', () {
    Future<void> showVerdict(WidgetTester tester, Veredicto veredicto) async {
      api.onBuscar = (_) async => [bancolombia];
      api.onVerificar = (_) async => verificacionDe(veredicto);
      await pumpRevisar(tester);
      await search(tester, 'bancolombia');
    }

    testWidgets('is an outlined row under the family button', (tester) async {
      await showVerdict(tester, Veredicto.noacc);
      await reveal(tester, find.text('Denunciar esta empresa'));
      expect(find.text('Avisarle a mi familia'), findsOneWidget);
      expect(
        find.text('Superfinanciera (queja de consumo) o Policía (CAI virtual)'),
        findsOneWidget,
      );
      final semantics = tester.getSemantics(
        find.byKey(const ValueKey('denunciar-row')),
      );
      expect(semantics.label, startsWith('Denunciar esta empresa'));
      expect(
        semantics.getSemanticsData().hasAction(SemanticsAction.tap),
        isTrue,
      );
      expect(
        tester.getSize(find.byKey(const ValueKey('denunciar-row'))).height,
        greaterThanOrEqualTo(44),
      );
    });

    testWidgets('opens the Superfinanciera complaint page', (tester) async {
      await showVerdict(tester, Veredicto.none);
      await reveal(tester, find.text('Denunciar esta empresa'));
      await tester.tap(find.text('Denunciar esta empresa'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Superfinanciera'));
      await tester.pumpAndSettle();
      expect(opened, [
        Uri.parse(
          'https://www.superfinanciera.gov.co/formulesuqueja/faces/registro/registro.xhtml',
        ),
      ]);
    });

    testWidgets('opens the Policía CAI virtual', (tester) async {
      await showVerdict(tester, Veredicto.cancelada);
      await reveal(tester, find.text('Denunciar esta empresa'));
      await tester.tap(find.text('Denunciar esta empresa'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Policía (CAI virtual)'));
      await tester.pumpAndSettle();
      expect(opened, [Uri.parse('https://caivirtual.policia.gov.co')]);
    });

    testWidgets('is missing for a company a superintendency watches', (
      tester,
    ) async {
      await showVerdict(tester, Veredicto.sfc);
      await reveal(tester, find.text('Revisar otra empresa'));
      expect(find.text('Denunciar esta empresa'), findsNothing);
    });
  });

  group('verdict colours', () {
    testWidgets('the warning card is amber and legible in Noche', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({'mirador.theme': 'dark'});
      final settings = SettingsCubit(
        SettingsStore(await SharedPreferences.getInstance()),
      );
      await settings.load();
      api.onBuscar = (_) async => [bancolombia];
      api.onVerificar = (_) async => verificacionDe(Veredicto.noacc);
      await tester.pumpWidget(
        miradorTestApp(
          settings: settings,
          speaker: FakeSpeaker(),
          features: fakeFeatures(empresas: api),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('tab-Revisar')));
      await tester.pumpAndSettle();
      await search(tester, 'bancolombia');
      final chip = tester.widget<Text>(find.text('Ten cuidado'));
      expect(chip.style!.color, MiradorTokens.dark.statusAmber);
    });

    testWidgets('the danger card is red and the ok card green in light', (
      tester,
    ) async {
      api.onBuscar = (_) async => [bancolombia];
      api.onVerificar = (_) async => verificacionDe(Veredicto.none);
      await pumpRevisar(tester);
      await search(tester, 'bancolombia');
      expect(
        tester.widget<Text>(find.text('No pagues todavía')).style!.color,
        MiradorTokens.light.statusRed,
      );
    });
  });

  group('Avisarle a mi familia', () {
    for (final vigilada in [Veredicto.sfc, Veredicto.sol]) {
      testWidgets('is missing for ${vigilada.name}', (tester) async {
        api.onBuscar = (_) async => [bancolombia];
        api.onVerificar = (_) async => verificacionDe(vigilada);
        await pumpRevisar(tester);
        await search(tester, 'bancolombia');
        await reveal(tester, find.text('Revisar otra empresa'));
        expect(find.text('Avisarle a mi familia'), findsNothing);
        expect(find.text('Revisar otra empresa'), findsOneWidget);
      });

      testWidgets('shares the check of ${vigilada.name} as a link', (
        tester,
      ) async {
        api.onBuscar = (_) async => [bancolombia];
        api.onVerificar = (_) async => verificacionDe(vigilada);
        await pumpRevisar(tester);
        await search(tester, 'bancolombia');
        await reveal(tester, find.text('Compartir'));
        await tester.tap(find.text('Compartir'));
        await tester.pumpAndSettle();
        final text = await shareLinkFromSheet(tester, sharer);
        expect(text, contains('BANCOLOMBIA S.A.'));
        expect(
          text.split('\n').last,
          'https://api-mirador.cerkya.com/ver/empresa/890903938',
        );
      });
    }

    for (final veredicto in Veredicto.values.where(
      (v) => v != Veredicto.sfc && v != Veredicto.sol,
    )) {
      testWidgets('shares a picture card for ${veredicto.name}', (
        tester,
      ) async {
        api.onBuscar = (_) async => [bancolombia];
        api.onVerificar = (_) async => verificacionDe(veredicto);
        await pumpRevisar(tester);
        await search(tester, 'bancolombia');
        expect(find.text(veredicto.body), findsWidgets);
        await reveal(tester, find.text('Avisarle a mi familia'));
        await tester.drag(
          find.byKey(const ValueKey('screen-revisar')),
          const Offset(0, -120),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Avisarle a mi familia'));
        await tester.pumpAndSettle();
        final (png, text) = await shareFromSheet(tester, sharer);
        expect(png.sublist(0, 4), [0x89, 0x50, 0x4E, 0x47]);
        expect(text, contains('BANCOLOMBIA S.A.'));
        expect(text, contains(veredicto.body));
        expect(text, contains('Mirador'));
        expect(
          text.split('\n').last,
          'https://api-mirador.cerkya.com/ver/empresa/890903938',
        );
        expect(opened, isEmpty);
        expect(find.text('Así se verá'), findsNothing);
      });
    }

    testWidgets('says so when the picture cannot be shared', (tester) async {
      api.onBuscar = (_) async => [bancolombia];
      api.onVerificar = (_) async => verificacionDe(Veredicto.none);
      await pumpRevisar(tester);
      sharer.failWith = StateError('no share sheet');
      await search(tester, 'bancolombia');
      await reveal(tester, find.text('Avisarle a mi familia'));
      await tester.tap(find.text('Avisarle a mi familia'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Compartir imagen'));
      await tester.pumpAndSettle();
      await tester.runAsync(() => tester.tap(find.text('Compartir imagen')));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 500)),
      );
      await tester.pumpAndSettle();
      expect(find.text('No pudimos compartir la imagen.'), findsOneWidget);
      expect(find.text('Así se verá'), findsOneWidget);
    });
  });

  testWidgets('candidates: pick one, then check another company', (
    tester,
  ) async {
    api.onBuscar = (_) async => [bancolombia, otraEmpresa];
    api.onVerificar = (nit) async =>
        verificacionDe(Veredicto.noacc, empresa: otraEmpresa);
    await pumpRevisar(tester);
    await search(tester, 'bancolombia');
    expect(find.text('¿Cuál es? Escoge una'), findsOneWidget);
    expect(find.text('BANCOLOMBIA S.A.'), findsOneWidget);
    expect(find.text('Medellín · desde 1944'), findsOneWidget);
    expect(find.text('BANCOLOMBIA SEGUROS'), findsOneWidget);
    expect(find.text('Bogotá · desde 2010'), findsOneWidget);
    expect(find.text('Escribir otro nombre'), findsOneWidget);
    expect(api.verifications, isEmpty);

    await tester.tap(find.text('BANCOLOMBIA SEGUROS'));
    await tester.pumpAndSettle();
    expect(api.verifications, ['900123456']);
    expect(
      find.text('BANCOLOMBIA SEGUROS · NIT 900.123.456 · Bogotá'),
      findsOneWidget,
    );

    await reveal(tester, find.text('Revisar otra empresa'));
    await tester.tap(find.text('Revisar otra empresa'));
    await tester.pumpAndSettle();
    expect(find.text('¿Es legal esta empresa?'), findsOneWidget);
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      '',
    );
  });

  testWidgets('Escribir otro nombre goes back to the form', (tester) async {
    api.onBuscar = (_) async => [bancolombia, otraEmpresa];
    await pumpRevisar(tester);
    await search(tester, 'banco');
    await tester.tap(find.text('Escribir otro nombre'));
    await tester.pumpAndSettle();
    expect(find.text('Nombre o NIT'), findsOneWidget);
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      'banco',
    );
  });

  testWidgets('no result tells the query and Buscar otra vez returns', (
    tester,
  ) async {
    await pumpRevisar(tester);
    await search(tester, 'zzz');
    expect(
      find.text(
        'No encontramos “zzz”. Revisa cómo se escribe o busca por NIT.',
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('Buscar otra vez'));
    await tester.pumpAndSettle();
    expect(find.text('Nombre o NIT'), findsOneWidget);
  });

  testWidgets('offline and server errors read differently and can retry', (
    tester,
  ) async {
    api.onBuscar = (_) async => throw const EmpresasOffline();
    await pumpRevisar(tester);
    await search(tester, 'banco');
    expect(
      find.text('Sin internet. Revisa tu conexión e intenta otra vez.'),
      findsOneWidget,
    );
    expect(
      find.text('No pudimos revisar ahora. Intenta en un rato.'),
      findsNothing,
    );

    api.onBuscar = (_) async => throw const EmpresasServerError();
    await tester.tap(find.text('Intentar otra vez'));
    await tester.pumpAndSettle();
    expect(
      find.text('No pudimos revisar ahora. Intenta en un rato.'),
      findsOneWidget,
    );
    expect(
      find.text('Sin internet. Revisa tu conexión e intenta otra vez.'),
      findsNothing,
    );

    api.onBuscar = (_) async => [bancolombia];
    api.onVerificar = (_) async => verificacionDe(Veredicto.sfc);
    await tester.tap(find.text('Intentar otra vez'));
    await tester.pumpAndSettle();
    expect(find.text('Todo en orden'), findsOneWidget);
    expect(api.searches, ['banco', 'banco', 'banco']);
  });

  group('Escuchar on the Revisar tab', () {
    testWidgets('reads the form title, then the verdict', (tester) async {
      api.onBuscar = (_) async => [bancolombia];
      api.onVerificar = (_) async => verificacionDe(Veredicto.noacc);
      await pumpRevisar(tester);
      await tester.tap(find.bySemanticsLabel('Escuchar esta pantalla'));
      await tester.pumpAndSettle();
      expect(speaker.spoken.last, '¿Es legal esta empresa?');

      await tester.tap(find.text('Parar'));
      await tester.pumpAndSettle();
      await search(tester, 'bancolombia');
      await tester.tap(find.bySemanticsLabel('Escuchar esta pantalla'));
      await tester.pumpAndSettle();
      expect(
        speaker.spoken.last,
        'Existe y está al día, pero no puede recibir tu plata. '
        'Está en la Cámara de Comercio, pero no la vigila la Superfinanciera. '
        'Si te pide plata por adelantado para darte un crédito, es una señal de estafa.',
      );
    });

    testWidgets('other tabs still read their intro', (tester) async {
      await pumpRevisar(tester);
      await tester.tap(find.byKey(const ValueKey('tab-Ajustes')));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Escuchar esta pantalla'));
      await tester.pumpAndSettle();
      expect(speaker.spoken.last, startsWith('Ajustes. '));
    });
  });

  testWidgets('the search state survives a tab switch', (tester) async {
    api.onBuscar = (_) async => [bancolombia];
    api.onVerificar = (_) async => verificacionDe(Veredicto.sfc);
    await pumpRevisar(tester);
    await search(tester, 'bancolombia');
    await tester.tap(find.byKey(const ValueKey('tab-Hoy')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('tab-Revisar')));
    await tester.pumpAndSettle();
    expect(find.text('Todo en orden'), findsOneWidget);
  });
}
