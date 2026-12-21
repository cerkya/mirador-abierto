import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mirador/src/hoy/aire.dart';
import 'package:mirador/src/hoy/aire_bars.dart';
import 'package:mirador/src/hoy/hoy_copy.dart';
import 'package:mirador/src/settings/settings.dart';
import 'package:mirador/src/ui/mirador_theme.dart';

import '../paraderos/fakes.dart' show FakeDeviceLocation;
import 'fakes.dart';
import 'hoy_harness.dart';

AireLectura lectura(int hora, double pm25, AireCategoria categoria) =>
    AireLectura(
      hora: DateTime.utc(2026, 12, 1, hora),
      pm25: pm25,
      categoria: categoria,
    );

final serie = [
  lectura(12, 14, AireCategoria.buena),
  lectura(13, 30, AireCategoria.buena),
  lectura(14, 45, AireCategoria.aceptable),
  lectura(15, 58, AireCategoria.daninaGruposSensibles),
];

Widget envoltura(Widget child, {double ancho = 360}) => MaterialApp(
  theme: MiradorTheme.light,
  home: Scaffold(
    body: Center(
      child: SizedBox(width: ancho, child: child),
    ),
  ),
);

void main() {
  group('AireLecturaVista', () {
    testWidgets('starts on the latest reading', (tester) async {
      await tester.pumpWidget(envoltura(AireLecturaVista(lecturas: serie)));
      await tester.pumpAndSettle();
      expect(find.text('58'), findsOneWidget);
      expect(find.text('Dañina para grupos sensibles'), findsWidgets);
      expect(
        find.text(AireCategoria.daninaGruposSensibles.consejo),
        findsOneWidget,
      );
      expect(find.text(medidoA(serie.last.hora)), findsOneWidget);
    });

    testWidgets('tapping a bar moves the value, hour and advice', (
      tester,
    ) async {
      await tester.pumpWidget(envoltura(AireLecturaVista(lecturas: serie)));
      await tester.pumpAndSettle();
      final barras = find.byKey(const ValueKey('aire-barras'));
      final caja = tester.getRect(barras);
      await tester.tapAt(Offset(caja.left + 6, caja.center.dy));
      await tester.pumpAndSettle();
      expect(find.text('14'), findsOneWidget);
      expect(find.text('Buena'), findsWidgets);
      expect(find.text(AireCategoria.buena.consejo), findsOneWidget);
      expect(find.text(medidoA(serie.first.hora)), findsOneWidget);
    });

    testWidgets('dragging along the bars follows the finger', (tester) async {
      await tester.pumpWidget(envoltura(AireLecturaVista(lecturas: serie)));
      await tester.pumpAndSettle();
      final caja = tester.getRect(find.byKey(const ValueKey('aire-barras')));
      final gesto = await tester.startGesture(
        Offset(caja.left + 4, caja.center.dy),
      );
      await tester.pump(const Duration(milliseconds: 150));
      expect(find.text('14'), findsOneWidget);
      await gesto.moveTo(Offset(caja.left + caja.width * 0.4, caja.center.dy));
      await tester.pump();
      expect(find.text('30'), findsOneWidget);
      await gesto.moveTo(Offset(caja.right - 4, caja.center.dy));
      await tester.pump();
      expect(find.text('58'), findsOneWidget);
      await gesto.up();
      await tester.pumpAndSettle();
      expect(find.text('58'), findsOneWidget);
    });

    testWidgets('the chart can be read and moved with accessibility', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(envoltura(AireLecturaVista(lecturas: serie)));
      await tester.pumpAndSettle();
      final barras = find.byKey(const ValueKey('aire-barras'));
      expect(tester.getSemantics(barras).label, startsWith('Aire por hora'));
      expect(tester.getSemantics(barras).value, contains('58'));
      tester.semantics.decrease(find.semantics.byLabel('Aire por hora'));
      await tester.pumpAndSettle();
      expect(find.text('45'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('one reading says it is the only one and never invents hours', (
      tester,
    ) async {
      await tester.pumpWidget(
        envoltura(AireLecturaVista(lecturas: [serie.last])),
      );
      await tester.pumpAndSettle();
      expect(find.text(aireSoloUltima), findsOneWidget);
      expect(find.text('58'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('aire-barras')));
      await tester.pumpAndSettle();
      expect(find.text('58'), findsOneWidget);
    });

    testWidgets('many readings do not claim to be the only one', (
      tester,
    ) async {
      await tester.pumpWidget(envoltura(AireLecturaVista(lecturas: serie)));
      await tester.pumpAndSettle();
      expect(find.text(aireSoloUltima), findsNothing);
    });

    testWidgets('the legend names the three colours', (tester) async {
      await tester.pumpWidget(envoltura(AireLecturaVista(lecturas: serie)));
      await tester.pumpAndSettle();
      for (final texto in ['Buena', 'Aceptable', 'Dañina']) {
        expect(
          find.descendant(
            of: find.byKey(const ValueKey('aire-leyenda')),
            matching: find.text(texto),
          ),
          findsOneWidget,
        );
      }
    });

    testWidgets('fits 360 dp at Máxima without overflow', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: MiradorTheme.light,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(2)),
            child: child!,
          ),
          home: Scaffold(
            body: SizedBox(
              width: 360,
              child: SingleChildScrollView(
                child: AireLecturaVista(lecturas: serie),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });

  group('the Aire screen', () {
    testWidgets('shows the real reading with its source', (tester) async {
      final h = HoyHarness(
        location: FakeDeviceLocation(position: cercaDeLasFerias),
      );
      await h.pump(tester);
      await reveal(tester, find.byKey(const ValueKey('hoy-aire-fila')));
      await tester.tap(find.byKey(const ValueKey('hoy-aire-fila')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('screen-aire')), findsOneWidget);
      await tester.tap(find.text('Ver el aire cerca de ti'));
      await tester.pumpAndSettle();
      expect(find.text('38'), findsOneWidget);
      expect(find.text('Buena'), findsWidgets);
      expect(find.text(AireCategoria.buena.consejo), findsOneWidget);
      expect(find.textContaining('Estación Las Ferias · a '), findsOneWidget);
      expect(find.text('Medido a las 7:00 p. m.'), findsOneWidget);
      expect(find.text(aireSource), findsOneWidget);
      expect(find.byKey(const ValueKey('aire-barras')), findsOneWidget);
    });

    testWidgets('from the big block it opens the same screen', (tester) async {
      final h = HoyHarness(
        location: FakeDeviceLocation(position: cercaDeLasFerias),
      );
      await h.pump(tester, movilidad: {Movilidad.pie});
      await tapText(tester, 'Ver el aire cerca de ti');
      await tapText(tester, 'Ver el aire en detalle');
      expect(find.byKey(const ValueKey('screen-aire')), findsOneWidget);
      expect(find.text('38'), findsOneWidget);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('screen-hoy')), findsOneWidget);
    });

    testWidgets('fits a 360 dp phone at Máxima', (tester) async {
      await loadFonts(tester);
      final h = HoyHarness(
        location: FakeDeviceLocation(position: cercaDeLasFerias),
      );
      await h.pump(
        tester,
        saved: {'mirador.text_size': 'max'},
        size: const Size(720, 2400),
      );
      await reveal(tester, find.byKey(const ValueKey('hoy-aire-fila')));
      await tester.tap(find.byKey(const ValueKey('hoy-aire-fila')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ver el aire cerca de ti'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final lista = tester.state<ScrollableState>(
        find.descendant(
          of: find.byKey(const ValueKey('screen-aire')),
          matching: find.byType(Scrollable),
        ),
      );
      for (var y = 0.0; y <= lista.position.maxScrollExtent; y += 300) {
        lista.position.jumpTo(y);
        await tester.pump();
        expect(tester.takeException(), isNull);
      }
      for (final texto in find.byType(Text).evaluate()) {
        if (texto.findAncestorWidgetOfExactType<CkButton>() != null) continue;
        final r = texto.renderObject! as RenderParagraph;
        expect(r.didExceedMaxLines, isFalse, reason: r.text.toPlainText());
      }
    });
  });
}
