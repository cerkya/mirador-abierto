import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mirador/src/quejas/dias_habiles.dart';
import 'package:mirador/src/quejas/dias_habiles_strip.dart';
import 'package:mirador/src/ui/mirador_theme.dart';
import 'package:mirador/src/ui/mirador_tokens.dart';

void main() {
  final radicada = DateTime(2026, 11, 13);

  group('avanceDelPlazo', () {
    test('counts the business days gone and marks today', () {
      final avance = avanceDelPlazo(radicada, DateTime(2026, 12, 2));
      expect(avance.hechos, 12);
      expect(avance.hoy, 11);
    });

    test('the day it was filed nothing has passed and nothing is today', () {
      final avance = avanceDelPlazo(radicada, radicada);
      expect(avance.hechos, 0);
      expect(avance.hoy, isNull);
    });

    test('a weekend or a holiday marks no cell as today', () {
      final sabado = avanceDelPlazo(radicada, DateTime(2026, 11, 21));
      expect(sabado.hechos, 4);
      expect(sabado.hoy, isNull);
      final festivo = avanceDelPlazo(radicada, DateTime(2026, 11, 16));
      expect(festivo.hechos, 0);
      expect(festivo.hoy, isNull);
    });

    test('on the deadline day the last cell is today', () {
      final avance = avanceDelPlazo(radicada, DateTime(2026, 12, 7));
      expect(avance.hechos, 15);
      expect(avance.hoy, 14);
    });

    test('after the deadline the strip is full and nothing is today', () {
      final avance = avanceDelPlazo(radicada, DateTime(2026, 12, 15));
      expect(avance.hechos, 15);
      expect(avance.hoy, isNull);
    });
  });

  group('festivosDelPlazo', () {
    test('lists the holidays the count skipped', () {
      expect(festivosDelPlazo(radicada, DateTime(2026, 12, 7)), [
        DateTime(2026, 11, 16),
      ]);
    });

    test('a weekday-free span has none', () {
      expect(
        festivosDelPlazo(DateTime(2026, 11, 27), DateTime(2026, 12, 4)),
        isEmpty,
      );
    });
  });

  group('DiasHabilesStrip', () {
    Future<void> pump(
      WidgetTester tester, {
      bool animations = true,
      double scale = 1,
    }) => tester.pumpWidget(
      MaterialApp(
        theme: MiradorTheme.light,
        home: MediaQuery(
          data: MediaQueryData(
            disableAnimations: !animations,
            textScaler: TextScaler.linear(scale),
          ),
          child: const Scaffold(
            body: Padding(
              padding: EdgeInsets.all(20),
              child: DiasHabilesStrip(hechos: 12, hoy: 11),
            ),
          ),
        ),
      ),
    );

    Color? color(WidgetTester tester, int k) {
      final box = tester.widget<DecoratedBox>(find.byKey(ValueKey('celda-$k')));
      return (box.decoration as BoxDecoration).color;
    }

    testWidgets('draws 15 cells: done in ink, today in accent, rest empty', (
      tester,
    ) async {
      await pump(tester);
      await tester.pump(const Duration(seconds: 2));
      final tokens = MiradorTokens.light;
      expect(find.byType(DiasHabilesStrip), findsOneWidget);
      for (var k = 0; k < 15; k++) {
        expect(find.byKey(ValueKey('celda-$k')), findsOneWidget);
      }
      expect(color(tester, 0), tokens.chosen);
      expect(color(tester, 10), tokens.chosen);
      expect(color(tester, 11), tokens.link);
      expect(color(tester, 12), tokens.hairline);
      expect(color(tester, 14), tokens.hairline);
    });

    testWidgets('fills in on entry, starting empty', (tester) async {
      await pump(tester);
      expect(color(tester, 0), tokens().hairline);
      await tester.pump(const Duration(seconds: 2));
      expect(color(tester, 0), tokens().chosen);
    });

    testWidgets('reduced motion draws it at once and never pulses', (
      tester,
    ) async {
      await pump(tester, animations: false);
      expect(color(tester, 0), tokens().chosen);
      expect(color(tester, 11), tokens().link);
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('the pulse ends, so the screen can settle', (tester) async {
      await pump(tester);
      await tester.pumpAndSettle();
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('says how far it is to a screen reader', (tester) async {
      await pump(tester);
      expect(
        find.bySemanticsLabel('Van 12 de 15 días hábiles; hoy es el día 12'),
        findsOneWidget,
      );
    });

    testWidgets('fits 360 dp at 200 % text', (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await pump(tester, scale: 2);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });
}

MiradorTokens tokens() => MiradorTokens.light;
