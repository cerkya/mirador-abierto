import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mirador/src/settings/settings.dart';

import '../hoy/hoy_harness.dart';

const pasos = [
  'Recarga desde tu celular con la app Smart One (con una cuenta TuyaPay) '
      'o con Maas.',
  r'La recarga mínima es de $9.000. Maas cobra $200.',
  'El saldo puede tardar hasta 30 minutos en llegar al sistema.',
  'Si tu celular no tiene NFC, activa la recarga en la taquilla de una '
      'estación o en el validador de un bus del SITP.',
];

const enlaces = {
  'Recargar con Maas en la web': 'https://recargasweb.tullaveplus.gov.co/',
  'Página de Maas': 'https://www.maasapp.co',
  'Página oficial de TransMilenio':
      'https://www.transmilenio.gov.co/viaje-en-transmi/medios-de-pago/'
      'como-recargar-la-tarjeta-tullave-desde-el-celular',
};

const direcciones = {
  'Recargar con Maas en la web': 'recargasweb.tullaveplus.gov.co',
  'Página de Maas': 'www.maasapp.co',
  'Página oficial de TransMilenio': 'www.transmilenio.gov.co',
};

void main() {
  late HoyHarness h;

  setUp(() {
    h = HoyHarness();
  });

  Finder pantalla() => find.byKey(const ValueKey('screen-tullave'));

  Future<void> abrir(
    WidgetTester tester, {
    Size size = const Size(720, 3200),
  }) async {
    await h.pump(tester, size: size);
    final fila = find.byKey(const ValueKey('hoy-tullave'));
    await reveal(tester, fila);
    await tester.tap(fila);
    await tester.pumpAndSettle();
    expect(pantalla(), findsOneWidget);
  }

  Future<void> mostrar(WidgetTester tester, Finder target) async {
    await tester.scrollUntilVisible(
      target,
      200,
      scrollable: find
          .descendant(of: pantalla(), matching: find.byType(Scrollable))
          .first,
    );
    await tester.pumpAndSettle();
  }

  testWidgets('the screen shows every verified fact and nothing about a '
      'balance', (tester) async {
    await abrir(tester);
    expect(
      find.descendant(
        of: find.byType(AppBar),
        matching: find.text('Recargar TuLlave'),
      ),
      findsOneWidget,
    );
    for (final paso in pasos) {
      await mostrar(tester, find.text(paso));
      expect(find.text(paso), findsOneWidget);
    }
    expect(find.textContaining('saldo actual'), findsNothing);
    expect(h.abiertas, isEmpty);
  });

  for (final MapEntry(key: titulo, value: url) in enlaces.entries) {
    testWidgets('«$titulo» opens $url', (tester) async {
      await abrir(tester);
      await mostrar(tester, find.text(titulo));
      final fila = find.ancestor(
        of: find.text(titulo),
        matching: find.byType(ListTile),
      );
      expect(
        find.descendant(of: fila, matching: find.byIcon(CkIcons.openInNew)),
        findsOneWidget,
      );
      await tester.tap(find.text(titulo));
      await tester.pumpAndSettle();
      expect(h.abiertas, [Uri.parse(url)]);
      expect(find.byType(SnackBar), findsNothing);
    });
  }

  for (final MapEntry(key: titulo, value: url) in enlaces.entries) {
    testWidgets('when «$titulo» cannot open, it says which address to type', (
      tester,
    ) async {
      h.abre = false;
      await abrir(tester);
      await mostrar(tester, find.text(titulo));
      await tester.tap(find.text(titulo));
      await tester.pumpAndSettle();
      expect(h.abiertas, [Uri.parse(url)]);
      expect(
        find.descendant(
          of: find.byType(SnackBar),
          matching: find.text(
            'No pudimos abrir la página. Escribe ${direcciones[titulo]} en '
            'tu navegador.',
          ),
        ),
        findsOneWidget,
      );
    });
  }

  for (final tema in [ThemeChoice.light, ThemeChoice.dark]) {
    testWidgets('at text scale 1.3 on 360 dp, ${tema.label}, Hoy and the '
        'screen fit', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await h.pump(tester, size: const Size(720, 8000));
      await h.settings.setTheme(tema);
      await tester.pumpAndSettle();
      final fila = find.byKey(const ValueKey('hoy-tullave'));
      await reveal(tester, fila);
      expect(tester.takeException(), isNull);
      expect(tester.getSize(fila).height, greaterThanOrEqualTo(44));
      await tester.tap(fila);
      await tester.pumpAndSettle();
      final contexto = tester.element(pantalla());
      expect(
        Theme.of(contexto).brightness,
        tema == ThemeChoice.dark ? Brightness.dark : Brightness.light,
      );
      expect(MediaQuery.textScalerOf(contexto).scale(10), closeTo(13, 0.01));
      for (final texto in [...pasos, ...enlaces.keys]) {
        expect(find.text(texto), findsOneWidget, reason: texto);
      }
      expect(tester.takeException(), isNull);
    });
  }
}
