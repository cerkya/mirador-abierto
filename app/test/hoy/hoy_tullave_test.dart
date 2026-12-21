import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mirador/src/settings/municipio.dart';
import 'package:mirador/src/settings/settings.dart';

import 'hoy_harness.dart';

void main() {
  late HoyHarness h;

  setUp(() {
    h = HoyHarness();
  });

  Finder fila() => find.byKey(const ValueKey('hoy-tullave'));

  testWidgets('with bus mode on, Hoy shows «Recargar TuLlave»', (tester) async {
    await h.pump(tester);
    await reveal(tester, fila());
    expect(
      find.descendant(of: fila(), matching: find.text('Recargar TuLlave')),
      findsOneWidget,
    );
  });

  testWidgets('outside Bogotá and Soacha, Hoy has no TuLlave row', (
    tester,
  ) async {
    await h.pump(tester);
    await h.settings.setMunicipio(
      const Municipio(
        codigo: '05001',
        nombre: 'Medellín',
        departamento: 'Antioquia',
      ),
    );
    await tester.pumpAndSettle();
    expect(fila(), findsNothing);
  });

  testWidgets('without bus mode, Hoy has no TuLlave row', (tester) async {
    await h.pump(tester, movilidad: {Movilidad.carro});
    expect(fila(), findsNothing);
    expect(find.text('Recargar TuLlave'), findsNothing);
  });

  testWidgets('a car-only Hoy still shows the air and WiFi rows', (
    tester,
  ) async {
    await h.pump(
      tester,
      movilidad: {Movilidad.carro},
      size: const Size(720, 8000),
    );
    expect(find.byKey(const ValueKey('hoy-aire-fila')), findsOneWidget);
    expect(find.byKey(const ValueKey('hoy-wifi')), findsOneWidget);
  });

  testWidgets('tapping the row opens the TuLlave screen', (tester) async {
    await h.pump(tester);
    await reveal(tester, fila());
    await tester.tap(fila());
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('screen-tullave')), findsOneWidget);
    expect(h.abiertas, isEmpty);
  });
}
