import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mirador/src/paraderos/geo.dart';
import 'package:mirador/src/paraderos/paradero.dart';
import 'package:mirador/src/paraderos/proximo_bus.dart';
import 'package:mirador/src/paraderos/salidas_models.dart';
import 'package:mirador/src/ui/horario_tag.dart';
import 'package:mirador/src/ui/mirador_header.dart';
import 'package:mirador/src/ui/mirador_theme.dart';
import 'package:mirador/src/ui/mirador_tokens.dart';

import 'salidas_fakes.dart';

const _chile = Paradero(
  id: 'troncal-07103',
  nombre: 'AV. Chile',
  tipo: ParaderoTipo.troncal,
  punto: GeoPoint(4.66, -74.07),
);

PrimerBus _bus(
  String ruta,
  String hacia,
  DateTime hora, {
  int? caminando = 5,
  List<String> anteriores = const [],
}) => PrimerBus(
  ruta: ruta,
  hacia: hacia,
  hora: hora,
  parada: _chile,
  minutosCaminando: caminando,
  anteriores: anteriores,
);

Widget _host(
  List<PrimerBus> buses, {
  bool reduce = false,
  double scale = 1,
  double width = 390,
}) => MaterialApp(
  theme: MiradorTheme.light,
  home: MediaQuery(
    data: MediaQueryData(
      size: Size(width, 800),
      disableAnimations: reduce,
      textScaler: TextScaler.linear(scale),
    ),
    child: Scaffold(
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(miradorGutter),
          child: ProximoBusPanel(buses: buses, ahora: ahora),
        ),
      ),
    ),
  ),
);

void main() {
  final buses = [
    _bus('B28', 'Portal Norte', a(15, 8)),
    _bus('G11', 'Usme', a(15, 12)),
    _bus('B28', 'Portal Norte', a(15, 20)),
  ];

  testWidgets('route chips show the red route pill and the minutes', (
    tester,
  ) async {
    await tester.pumpWidget(_host(buses));
    await tester.pumpAndSettle();
    expect(find.text('8 min'), findsOneWidget);
    expect(find.text('12 min'), findsOneWidget);
    final pill = tester.widget<Container>(
      find
          .ancestor(
            of: find.descendant(
              of: find.byKey(const ValueKey('chip-B28-Portal Norte')),
              matching: find.text('B28'),
            ),
            matching: find.byType(Container),
          )
          .first,
    );
    final tokens = tester.element(find.text('B28').first).mirador;
    expect((pill.decoration as BoxDecoration).color, tokens.routePill);
    expect(find.byKey(const ValueKey('chip-B28-Portal Norte')), findsOneWidget);
    expect(find.byKey(const ValueKey('chip-G11-Usme')), findsOneWidget);
  });

  testWidgets('the big minutes are ink and carry the Horario tag', (
    tester,
  ) async {
    await tester.pumpWidget(_host(buses));
    await tester.pumpAndSettle();
    final big = find.byKey(const ValueKey('proximo-minutos'));
    expect(tester.widget<Text>(big).data, '8');
    final context = tester.element(big);
    expect(tester.widget<Text>(big).style?.color, context.ck.textPrimary);
    expect(find.byType(HorarioTag), findsOneWidget);
    expect(find.text('Son horarios, no tiempos en vivo.'), findsOneWidget);
  });

  testWidgets('picking a chip changes the big minutes and the route', (
    tester,
  ) async {
    await tester.pumpWidget(_host(buses));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('chip-G11-Usme')));
    await tester.pumpAndSettle();
    final big = find.byKey(const ValueKey('proximo-minutos'));
    expect(tester.widget<Text>(big).data, '12');
    expect(find.textContaining('G11 hacia Usme'), findsWidgets);
    expect(
      find.textContaining('Sal a las 3:07\u00A0p.\u00A0m.'),
      findsOneWidget,
    );
    expect(find.textContaining('m..', findRichText: true), findsNothing);
  });

  testWidgets('leave time is the departure minus the walk', (tester) async {
    await tester.pumpWidget(_host(buses));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Sal a las 3:03\u00A0p.\u00A0m.', findRichText: true),
      findsOneWidget,
    );
  });

  testWidgets('with no walking time the leave line is omitted', (tester) async {
    await tester.pumpWidget(
      _host([_bus('B28', 'Portal Norte', a(15, 8), caminando: null)]),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Sal a las', findRichText: true), findsNothing);
    expect(find.byKey(const ValueKey('proximo-minutos')), findsOneWidget);
  });

  testWidgets('Después lists the later departures, not the chosen one', (
    tester,
  ) async {
    await tester.pumpWidget(_host(buses));
    await tester.pumpAndSettle();
    expect(find.text('Después'), findsOneWidget);
    expect(find.text('3:12\u00A0p.\u00A0m.'), findsOneWidget);
    expect(find.text('3:20\u00A0p.\u00A0m.'), findsOneWidget);
    expect(find.text('3:08\u00A0p.\u00A0m.'), findsNothing);
    final later = tester.widget<Text>(find.text('3:12\u00A0p.\u00A0m.'));
    final context = tester.element(find.text('3:12\u00A0p.\u00A0m.'));
    expect(later.style?.color, isNot(context.mirador.statusGreen));
  });

  testWidgets('the rail is only Tú when no pattern, the route not repeated', (
    tester,
  ) async {
    await tester.pumpWidget(_host(buses));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('rail-stop-origen')), findsNothing);
    expect(find.text('B28'), findsOneWidget);
    expect(find.byKey(const ValueKey('rail-stop-tu')), findsOneWidget);
    expect(find.textContaining('Tú, AV. Chile'), findsOneWidget);
    expect(find.byKey(const ValueKey('rail-stop-previa-0')), findsNothing);
  });

  testWidgets('previous stops from the pattern sit above Tú', (tester) async {
    await tester.pumpWidget(
      _host([
        _bus(
          'B28',
          'Portal Norte',
          a(15, 8),
          anteriores: ['Calle 85', 'Calle 76'],
        ),
      ]),
    );
    await tester.pumpAndSettle();
    expect(find.text('Calle 85'), findsOneWidget);
    expect(find.text('Calle 76'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Calle 85')).dy,
      lessThan(tester.getTopLeft(find.text('Calle 76')).dy),
    );
    expect(
      tester.getTopLeft(find.text('Calle 76')).dy,
      lessThan(tester.getTopLeft(find.textContaining('Tú, AV. Chile')).dy),
    );
  });

  testWidgets('the rail implies no live tracking', (tester) async {
    await tester.pumpWidget(_host(buses));
    await tester.pumpAndSettle();
    expect(find.textContaining('viene hacia ti'), findsNothing);
    expect(find.byKey(const ValueKey('rail-bus')), findsNothing);
    expect(find.text('Son horarios, no tiempos en vivo.'), findsOneWidget);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('Letra grande at 360 dp does not overflow', (tester) async {
    await tester.pumpWidget(
      _host(
        [
          _bus('B28', 'Portal Norte', a(15, 8), anteriores: ['Calle 85']),
          _bus('G11', 'Usme', a(15, 12)),
        ],
        scale: 2,
        width: 360,
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
