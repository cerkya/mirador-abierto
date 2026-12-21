import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mirador/src/hoy/hoy_copy.dart';
import 'package:mirador/src/hoy/stored_catalog.dart';

import 'dinero_fixtures.dart';
import 'hoy_harness.dart';

const _hoyEnElReloj = '2026-10-01';

void main() {
  Finder tarjeta() => find.byKey(const ValueKey('hoy-dinero'));

  Finder enTarjeta(String texto) =>
      find.descendant(of: tarjeta(), matching: find.text(texto));

  testWidgets("today's TRM is the dollar today, with the usura and sources", (
    tester,
  ) async {
    final h = HoyHarness(
      dinero: FakeDineroCatalog(
        guardado: dineroDeEjemplo(trmFecha: _hoyEnElReloj),
      ),
    );
    await h.pump(tester);
    await reveal(tester, tarjeta());
    expect(enTarjeta(dineroTitle), findsOneWidget);
    expect(enTarjeta('Dólar hoy (TRM)'), findsOneWidget);
    expect(enTarjeta(r'$3.486,37'), findsOneWidget);
    expect(enTarjeta('TRM del 1 de octubre de 2026'), findsOneWidget);
    expect(enTarjeta('Tasa de usura'), findsOneWidget);
    expect(enTarjeta('29,27 %'), findsOneWidget);
    expect(
      enTarjeta(
        'Consumo y ordinario, del 1 de diciembre de 2026 al '
        '31 de diciembre de 2026',
      ),
      findsOneWidget,
    );
    expect(
      enTarjeta(
        'Fuente: Superintendencia Financiera de Colombia - TRM y '
        'Superintendencia Financiera de Colombia - Interés bancario '
        'corriente (datos abiertos)',
      ),
      findsOneWidget,
    );
  });

  testWidgets('an old TRM shows its date and never says hoy', (tester) async {
    final h = HoyHarness(
      dinero: FakeDineroCatalog(guardado: dineroDeEjemplo()),
    );
    await h.pump(tester);
    await reveal(tester, tarjeta());
    expect(enTarjeta('Dólar hoy (TRM)'), findsNothing);
    expect(enTarjeta('Dólar (TRM)'), findsOneWidget);
    expect(
      enTarjeta('TRM del 10 de diciembre de 2026, no la de hoy'),
      findsOneWidget,
    );
  });

  testWidgets('a saved copy offline says when it was saved', (tester) async {
    final h = HoyHarness(
      dinero: FakeDineroCatalog(
        guardado: dineroDeEjemplo(),
        onRefresh: () async =>
            (status: CatalogRefresh.unreachable, value: null),
      ),
    );
    await h.pump(tester);
    await reveal(tester, tarjeta());
    expect(
      enTarjeta(
        'No pudimos actualizar. Estos son los datos guardados el '
        '10 de diciembre de 2026.',
      ),
      findsOneWidget,
    );
    expect(enTarjeta(r'$3.486,37'), findsOneWidget);
  });

  testWidgets('a missing TRM says no disponible, the usura still shows', (
    tester,
  ) async {
    final h = HoyHarness(
      dinero: FakeDineroCatalog(guardado: dineroDeEjemplo(sinTrm: true)),
    );
    await h.pump(tester);
    await reveal(tester, tarjeta());
    expect(enTarjeta('Dólar (TRM)'), findsOneWidget);
    expect(enTarjeta(dineroNoDisponible), findsOneWidget);
    expect(enTarjeta('29,27 %'), findsOneWidget);
  });

  testWidgets('missing tasas say no disponible, the TRM still shows', (
    tester,
  ) async {
    final sinTasas = HoyHarness(
      dinero: FakeDineroCatalog(guardado: dineroDeEjemplo(sinTasas: true)),
    );
    await sinTasas.pump(tester);
    await reveal(tester, tarjeta());
    expect(enTarjeta('Tasa de usura'), findsOneWidget);
    expect(enTarjeta(dineroNoDisponible), findsOneWidget);
    expect(enTarjeta(r'$3.486,37'), findsOneWidget);
    expect(enTarjeta(dineroOtras), findsNothing);
  });

  testWidgets('the other modalidades open on tap', (tester) async {
    final h = HoyHarness(
      dinero: FakeDineroCatalog(guardado: dineroDeEjemplo()),
    );
    await h.pump(tester);
    await reveal(tester, enTarjeta(dineroOtras));
    expect(enTarjeta('Consumo bajo monto'), findsNothing);
    expect(
      tester
          .getSize(
            find.ancestor(
              of: enTarjeta(dineroOtras),
              matching: find.byType(InkWell),
            ),
          )
          .height,
      greaterThanOrEqualTo(44),
    );
    await tapText(tester, dineroOtras);
    expect(enTarjeta('Consumo bajo monto'), findsOneWidget);
    expect(
      enTarjeta('Usura 73,19 % · Interés bancario corriente 48,79 %'),
      findsOneWidget,
    );
  });

  testWidgets('no copy and no network asks to retry, like the WiFi card', (
    tester,
  ) async {
    final catalog = FakeDineroCatalog(
      onRefresh: () async => (status: CatalogRefresh.unreachable, value: null),
    );
    final h = HoyHarness(dinero: catalog);
    await h.pump(tester);
    await reveal(tester, enTarjeta(dineroOfflineMessage));
    catalog.onRefresh = () async =>
        (status: CatalogRefresh.updated, value: dineroDeEjemplo());
    final reintentar = find.descendant(
      of: tarjeta(),
      matching: find.text('Intentar otra vez'),
    );
    await reveal(tester, reintentar);
    await tester.tap(reintentar);
    await tester.pumpAndSettle();
    expect(enTarjeta(r'$3.486,37'), findsOneWidget);
  });

  testWidgets('no copy and a server error says it could not', (tester) async {
    final h = HoyHarness(
      dinero: FakeDineroCatalog(
        onRefresh: () async => (status: CatalogRefresh.failed, value: null),
      ),
    );
    await h.pump(tester);
    await reveal(tester, enTarjeta(dineroFailureMessage));
  });

  testWidgets('Escuchar reads the dinero card', (tester) async {
    final h = HoyHarness(
      dinero: FakeDineroCatalog(guardado: dineroDeEjemplo()),
    );
    await h.pump(tester);
    await tester.tap(find.bySemanticsLabel('Escuchar esta pantalla'));
    await tester.pumpAndSettle();
    final text = h.speaker.spoken.single;
    expect(text, contains('Dinero hoy.'));
    expect(
      text,
      contains(
        'Dólar, TRM del 10 de diciembre de 2026, no la de hoy: '
        '3.486 pesos con 37 centavos.',
      ),
    );
    expect(text, contains('29,27 por ciento'));
  });
}
