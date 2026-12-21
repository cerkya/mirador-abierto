import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mirador/src/paraderos/paradero.dart';
import 'package:mirador/src/rutas/donde_vas.dart';
import 'package:mirador/src/ui/mirador_theme.dart';

import 'rutas_fakes.dart';

void main() {
  testWidgets('a recent sitio chip shows the sitio name', (tester) async {
    final index = await rutasIndex();
    Paradero stop(String id) => index.paraderos.firstWhere((p) => p.id == id);
    await tester.pumpWidget(
      MaterialApp(
        theme: MiradorTheme.light,
        home: Scaffold(
          body: DondeVasContenido(
            recientes: [
              LugarEncontrado(stop('troncal-02000'), sitio: santafe),
              LugarEncontrado(stop('zonal-001A00')),
            ],
          ),
        ),
      ),
    );
    expect(find.byKey(const ValueKey('reciente-osm-w100')), findsOne);
    expect(find.text('Centro Comercial Santafé'), findsOne);
    expect(find.byKey(const ValueKey('reciente-troncal-02000')), findsNothing);
    expect(find.byKey(const ValueKey('reciente-zonal-001A00')), findsOne);
    expect(find.text('C.C. Iserra 100'), findsOne);
  });
}
