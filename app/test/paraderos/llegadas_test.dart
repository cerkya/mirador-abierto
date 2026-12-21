import 'dart:async';
import 'dart:convert';

import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mirador/src/paraderos/geo.dart';
import 'package:mirador/src/paraderos/llegadas_api.dart';
import 'package:mirador/src/paraderos/llegadas_models.dart';
import 'package:mirador/src/paraderos/paradero.dart';
import 'package:mirador/src/paraderos/paraderos_cubit.dart';
import 'package:mirador/src/paraderos/paraderos_state.dart';
import 'package:mirador/src/paraderos/proximo_bus.dart';
import 'package:mirador/src/paraderos/salidas_models.dart';
import 'package:mirador/src/ui/mirador_header.dart';
import 'package:mirador/src/ui/mirador_theme.dart';

import 'fakes.dart';
import 'llegadas_fakes.dart';
import 'salidas_fakes.dart';

const _chile = Paradero(
  id: 'troncal-07103',
  nombre: 'AV. Chile',
  tipo: ParaderoTipo.troncal,
  punto: GeoPoint(4.66, -74.07),
);

PrimerBus _bus(String ruta, String hacia, DateTime hora) => PrimerBus(
  ruta: ruta,
  hacia: hacia,
  hora: hora,
  parada: _chile,
  minutosCaminando: 5,
);

BusEnVivo _enVivo(Llegada llegada, {int? caminando = 3}) =>
    BusEnVivo(llegada: llegada, parada: _chile, minutosCaminando: caminando);

Widget _host(
  List<PrimerBus> buses, {
  BusEnVivo? enVivo,
  double scale = 1,
  double width = 390,
  bool dark = false,
  ValueChanged<String>? onVerDondeVa,
  Widget? mapa,
}) => MaterialApp(
  theme: dark ? MiradorTheme.dark : MiradorTheme.light,
  home: MediaQuery(
    data: MediaQueryData(
      size: Size(width, 800),
      textScaler: TextScaler.linear(scale),
    ),
    child: Scaffold(
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(miradorGutter),
          child: ProximoBusPanel(
            buses: buses,
            ahora: ahora,
            enVivo: enVivo,
            onVerDondeVa: onVerDondeVa,
            mapa: mapa,
          ),
        ),
      ),
    ),
  ),
);

void main() {
  group('parseLlegadas', () {
    test('reads the answer, soonest first', () {
      final llegadas = parseLlegadas(
        jsonEncode({
          'fuente': 'en_vivo',
          'generado': '2026-12-14T14:43:25.000Z',
          'llegadas': [
            {
              'ruta': 'K23',
              'hacia': 'Portal Eldorado',
              'minutos': 1,
              'llega': '2026-12-14T14:44:01.000Z',
            },
            {
              'ruta': 'C15',
              'hacia': 'Portal Suba',
              'minutos': 0,
              'llega': '2026-12-14T14:43:46.000Z',
            },
          ],
        }),
      );
      expect(llegadas, [
        Llegada(
          ruta: 'C15',
          hacia: 'Portal Suba',
          minutos: 0,
          llega: DateTime.parse('2026-12-14T14:43:46.000Z').toLocal(),
        ),
        Llegada(
          ruta: 'K23',
          hacia: 'Portal Eldorado',
          minutos: 1,
          llega: DateTime.parse('2026-12-14T14:44:01.000Z').toLocal(),
        ),
      ]);
    });

    test('skips entries it cannot read', () {
      final llegadas = parseLlegadas(
        jsonEncode({
          'fuente': 'en_vivo',
          'llegadas': [
            {'ruta': '', 'hacia': 'X', 'minutos': 1, 'llega': iso(ahora)},
            {'ruta': 'C15', 'hacia': 'X', 'minutos': -1, 'llega': iso(ahora)},
            {'ruta': 'C15', 'hacia': 'X', 'minutos': 1, 'llega': 'nunca'},
            {'ruta': 'C15', 'hacia': 'Suba', 'minutos': 2, 'llega': iso(ahora)},
          ],
        }),
      );
      expect(llegadas.single.hacia, 'Suba');
    });

    test('anything that is not a live answer is a FormatException', () {
      for (final body in [
        'no es json',
        '{"llegadas":[]}',
        '{"fuente":"horario","llegadas":[]}',
        '{"fuente":"en_vivo"}',
      ]) {
        expect(() => parseLlegadas(body), throwsFormatException);
      }
    });
  });

  group('HttpLlegadasApi', () {
    late List<http.Request> requests;

    HttpLlegadasApi apiWith(Future<http.Response> Function() handler) {
      requests = [];
      return HttpLlegadasApi(
        client: MockClient((request) {
          requests.add(request);
          return handler();
        }),
        baseUrl: 'https://api.test',
      );
    }

    test('sends only the stop id: GET, no query, no body', () async {
      final api = apiWith(
        () async => http.Response.bytes(
          utf8.encode(
            jsonEncode({
              'fuente': 'en_vivo',
              'generado': iso(ahora),
              'llegadas': [
                {
                  'ruta': 'C15',
                  'hacia': 'Portal Suba',
                  'minutos': 3,
                  'llega': iso(ahora),
                },
              ],
            }),
          ),
          200,
        ),
      );
      final llegadas = await api.fetch('zonal-395A00');
      final request = requests.single;
      expect(request.method, 'GET');
      expect(
        request.url.toString(),
        'https://api.test/v1/paraderos/zonal-395A00/llegadas',
      );
      expect(request.url.query, isEmpty);
      expect(request.body, isEmpty);
      expect(llegadas.single.minutos, 3);
    });

    test('a 503, a 404 or a bad body is unavailable', () async {
      for (final response in [
        http.Response('{"error":"llegadas_unavailable"}', 503),
        http.Response('{"error":"paradero_no_encontrado"}', 404),
        http.Response('no es json', 200),
      ]) {
        final api = apiWith(() async => response);
        await expectLater(
          api.fetch('troncal-09122'),
          throwsA(isA<LlegadasUnavailable>()),
        );
      }
    });

    test('no connection is offline', () async {
      final api = apiWith(() async => throw http.ClientException('sin red'));
      await expectLater(
        api.fetch('troncal-09122'),
        throwsA(isA<LlegadasOffline>()),
      );
    });
  });

  group('the cubit', () {
    late FakeLlegadasApi api;

    Future<ParaderosCubit> showResults(
      WidgetTester tester,
      Future<List<Llegada>> Function(String id) onFetch,
    ) async {
      api = FakeLlegadasApi(onFetch);
      final cubit = ParaderosCubit(
        FakeParaderosCatalog(index: await sampleIndex()),
        FakeDeviceLocation(),
        llegadas: api,
        now: () => ahora,
      );
      addTearDown(cubit.close);
      await cubit.ensureLoaded();
      await cubit.useMyLocation();
      await tester.pump();
      return cubit;
    }

    testWidgets('asks only for the nearest stop, once shown', (tester) async {
      final cubit = await showResults(
        tester,
        (id) async => [llegada('C15', 'Portal Suba', 4)],
      );
      expect(api.asked, isEmpty);
      cubit.verEnVivo();
      await tester.pump();
      expect(api.asked, ['troncal-07103']);
      expect(
        cubit.state.enVivo,
        LlegadasParada('troncal-07103', [llegada('C15', 'Portal Suba', 4)]),
      );
      expect(
        cubit.state.proximoEnVivo?.llegada,
        llegada('C15', 'Portal Suba', 4),
      );
      expect(cubit.state.proximoEnVivo?.parada.id, 'troncal-07103');
      cubit.pausarEnVivo();
    });

    testWidgets('asks again every 30 s and stops when paused', (tester) async {
      final cubit = await showResults(
        tester,
        (id) async => [llegada('C15', 'Portal Suba', 4)],
      );
      cubit.verEnVivo();
      await tester.pump();
      await tester.pump(const Duration(seconds: 29));
      expect(api.asked, hasLength(1));
      await tester.pump(const Duration(seconds: 1));
      expect(api.asked, hasLength(2));
      await tester.pump(llegadasCada);
      expect(api.asked, hasLength(3));
      cubit.pausarEnVivo();
      await tester.pump();
      expect(cubit.state.enVivo, isNull);
      await tester.pump(llegadasCada * 4);
      expect(api.asked, hasLength(3));
      cubit.verEnVivo();
      await tester.pump();
      expect(api.asked, hasLength(4));
      cubit.pausarEnVivo();
    });

    testWidgets('a new nearest stop restarts the asking for that stop', (
      tester,
    ) async {
      final cubit = await showResults(
        tester,
        (id) async => [llegada('C15', 'Portal Suba', 4)],
      );
      cubit.verEnVivo();
      await tester.pump();
      final portal = cubit.index!.paraderos.firstWhere(
        (p) => p.id == 'troncal-02000',
      );
      await cubit.pickStation(portal);
      await tester.pump();
      final nueva = cubit.state.results.first.paradero.id;
      expect(nueva, isNot('troncal-07103'));
      expect(api.asked, ['troncal-07103', nueva]);
      expect(cubit.state.enVivo?.paraderoId, nueva);
      await tester.pump(llegadasCada);
      expect(api.asked, ['troncal-07103', nueva, nueva]);
      cubit.pausarEnVivo();
    });

    testWidgets('a late answer for the previous stop is dropped', (
      tester,
    ) async {
      final tarde = Completer<List<Llegada>>();
      final cubit = await showResults(
        tester,
        (id) => id == 'troncal-07103' ? tarde.future : Future.value(const []),
      );
      cubit.verEnVivo();
      await tester.pump();
      final portal = cubit.index!.paraderos.firstWhere(
        (p) => p.id == 'troncal-02000',
      );
      await cubit.pickStation(portal);
      await tester.pump();
      tarde.complete([llegada('C15', 'Portal Suba', 4)]);
      await tester.pump();
      expect(cubit.state.enVivo?.paraderoId, isNot('troncal-07103'));
      expect(cubit.state.proximoEnVivo, isNull);
      cubit.pausarEnVivo();
    });

    testWidgets('a failure clears the live answer silently', (tester) async {
      var falla = false;
      final cubit = await showResults(tester, (id) async {
        if (falla) throw const LlegadasUnavailable();
        return [llegada('C15', 'Portal Suba', 4)];
      });
      cubit.verEnVivo();
      await tester.pump();
      expect(cubit.state.proximoEnVivo, isNotNull);
      falla = true;
      await tester.pump(llegadasCada);
      expect(cubit.state.proximoEnVivo, isNull);
      expect(cubit.state.status, ParaderosStatus.results);
      cubit.pausarEnVivo();
    });

    testWidgets('the big live number is the first bus the rider can reach', (
      tester,
    ) async {
      var llegadas = [
        llegada('C15', 'Portal Suba', 1),
        llegada('K23', 'Portal Eldorado', 6),
      ];
      final cubit = await showResults(tester, (id) async => llegadas);
      cubit.verEnVivo();
      await tester.pump();
      expect(cubit.state.results.first.minutosCaminando, 1);
      expect(
        cubit.state.proximoEnVivo?.llegada,
        llegada('K23', 'Portal Eldorado', 6),
      );
      llegadas = [llegada('C15', 'Portal Suba', 1)];
      await tester.pump(llegadasCada);
      expect(cubit.state.enVivo?.llegadas, llegadas);
      expect(cubit.state.proximoEnVivo, isNull);
      cubit.pausarEnVivo();
    });

    testWidgets('without a live source nothing is asked', (tester) async {
      final cubit = ParaderosCubit(
        FakeParaderosCatalog(index: await sampleIndex()),
        FakeDeviceLocation(),
      );
      addTearDown(cubit.close);
      await cubit.ensureLoaded();
      await cubit.useMyLocation();
      cubit.verEnVivo();
      await tester.pump(llegadasCada);
      expect(cubit.state.enVivo, isNull);
    });
  });

  group('ProximoBusPanel live', () {
    final buses = [
      _bus('B28', 'Portal Norte', a(15, 8)),
      _bus('G11', 'Usme', a(15, 12)),
    ];

    testWidgets('shows the live minutes, route, «En vivo» mark and when to '
        'leave', (tester) async {
      await tester.pumpWidget(
        _host(buses, enVivo: _enVivo(llegada('C15', 'Portal Suba', 4))),
      );
      await tester.pumpAndSettle();
      final big = find.byKey(const ValueKey('proximo-minutos'));
      expect(tester.widget<Text>(big).data, '4');
      expect(find.byKey(const ValueKey('proximo-en-vivo')), findsOneWidget);
      expect(find.text(salidasHorarioNote), findsNothing);
      expect(
        find.textContaining(
          'C15 hacia Portal Suba. Sal a las ${horaCorta(a(15, 1))}',
          findRichText: true,
        ),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(
          'Tú, AV. Chile. C15 hacia Portal Suba llega en 4 minutos. En vivo.',
        ),
        findsOneWidget,
      );
    });

    for (final minutos in [0, 4, 5]) {
      testWidgets('a live bus in $minutos min, sooner than the 5 min walk, '
          'gives way to the timetable', (tester) async {
        await tester.pumpWidget(
          _host(
            buses,
            enVivo: _enVivo(
              llegada('C15', 'Portal Suba', minutos),
              caminando: 5,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<Text>(find.byKey(const ValueKey('proximo-minutos')))
              .data,
          '8',
        );
        expect(find.byKey(const ValueKey('proximo-en-vivo')), findsNothing);
        expect(find.text(salidasHorarioNote), findsOneWidget);
        expect(
          find.textContaining(
            'B28 hacia Portal Norte. Sal a las ${horaCorta(a(15, 3))}',
            findRichText: true,
          ),
          findsOneWidget,
        );
        expect(find.textContaining('C15', findRichText: true), findsNothing);
      });
    }

    testWidgets('picking a timetable chip goes back to the timetable', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(buses, enVivo: _enVivo(llegada('C15', 'Portal Suba', 4))),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('chip-G11-Usme')));
      await tester.pumpAndSettle();
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('proximo-minutos'))).data,
        '12',
      );
      expect(find.text(salidasHorarioNote), findsOneWidget);
      expect(find.text('En vivo'), findsNothing);
    });

    group('the live chip', () {
      final conC15 = [
        _bus('C15', 'Portal Suba', a(15, 6)),
        _bus('B28', 'Portal Norte', a(15, 8)),
        _bus('G11', 'Usme', a(15, 12)),
      ];
      final vivo = _enVivo(llegada('C15', 'Portal Suba', 4));
      const chipVivo = ValueKey('chip-en-vivo');
      Finder grande() => find.byKey(const ValueKey('proximo-minutos'));

      testWidgets('comes first, selected, and its route has no second chip', (
        tester,
      ) async {
        await tester.pumpWidget(
          _host(conC15, enVivo: vivo, onVerDondeVa: (_) {}),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(chipVivo), findsOneWidget);
        expect(
          find.byKey(const ValueKey('chip-C15-Portal Suba')),
          findsNothing,
        );
        expect(
          tester.getTopLeft(find.byKey(chipVivo)).dx,
          lessThan(
            tester
                .getTopLeft(find.byKey(const ValueKey('chip-B28-Portal Norte')))
                .dx,
          ),
        );
        expect(
          find.descendant(
            of: find.byKey(chipVivo),
            matching: find.text('4 min · En vivo'),
          ),
          findsOneWidget,
        );
        expect(
          tester.getSemantics(find.byKey(chipVivo)),
          isSemantics(
            label: 'C15 hacia Portal Suba, en 4 minutos, en vivo',
            isSelected: true,
            isButton: true,
          ),
        );
        expect(
          tester.getSemantics(find.byKey(const ValueKey('chip-G11-Usme'))),
          isSemantics(isSelected: false),
        );
      });

      testWidgets('a tap on a route, then on the live chip, brings the live '
          'arrival and «Ver dónde va» back', (tester) async {
        await tester.pumpWidget(
          _host(conC15, enVivo: vivo, onVerDondeVa: (_) {}),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('chip-G11-Usme')));
        await tester.pumpAndSettle();
        expect(tester.widget<Text>(grande()).data, '12');
        expect(find.byKey(const ValueKey('proximo-en-vivo')), findsNothing);
        expect(find.text('Ver dónde va'), findsNothing);
        expect(find.byKey(chipVivo), findsOneWidget);
        expect(
          tester.getSemantics(find.byKey(chipVivo)),
          isSemantics(isSelected: false),
        );
        await tester.tap(find.byKey(chipVivo));
        await tester.pumpAndSettle();
        expect(tester.widget<Text>(grande()).data, '4');
        expect(find.byKey(const ValueKey('proximo-en-vivo')), findsOneWidget);
        expect(find.text('Ver dónde va'), findsOneWidget);
      });

      testWidgets('«Después» says it is a timetable and leaves out the '
          'departure the live bus replaces', (tester) async {
        await tester.pumpWidget(
          _host([
            ...conC15,
            _bus('C15', 'Portal Suba', a(15, 18)),
          ], enVivo: vivo),
        );
        await tester.pumpAndSettle();
        final encabezado = find.ancestor(
          of: find.text('Después'),
          matching: find.byType(Row),
        );
        expect(
          find.descendant(of: encabezado, matching: find.text('Horario')),
          findsOneWidget,
        );
        expect(find.text(horaCorta(a(15, 6))), findsNothing);
        for (final hora in [a(15, 8), a(15, 12), a(15, 18)]) {
          expect(find.text(horaCorta(hora)), findsOneWidget);
        }
        expect(
          tester.getSemantics(
            find.byKey(const ValueKey('chip-B28-Portal Norte')),
          ),
          isSemantics(
            label: 'B28 hacia Portal Norte, en 8 minutos, según horario',
          ),
        );
      });

      testWidgets('«Después» leaves out the live stop\'s own departure when '
          'another stop lists the same route first', (tester) async {
        const otra = Paradero(
          id: 'zonal-100A01',
          nombre: 'Cra. 30 – Calle 72',
          tipo: ParaderoTipo.zonal,
          punto: GeoPoint(4.6611, -74.0749),
        );
        await tester.pumpWidget(
          _host([
            PrimerBus(
              ruta: 'C15',
              hacia: 'Portal Suba',
              hora: a(15, 7),
              parada: otra,
              minutosCaminando: 6,
            ),
            _bus('C15', 'Portal Suba', a(15, 9)),
            _bus('B28', 'Portal Norte', a(15, 12)),
          ], enVivo: _enVivo(llegada('C15', 'Portal Suba', 9), caminando: 5)),
        );
        await tester.pumpAndSettle();
        expect(find.text(horaCorta(a(15, 9))), findsNothing);
        expect(find.text(horaCorta(a(15, 12))), findsOneWidget);
      });

      testWidgets('a route picked earlier does not hide a map opened later', (
        tester,
      ) async {
        String? pedida;
        await tester.pumpWidget(
          _host(conC15, enVivo: vivo, onVerDondeVa: (r) => pedida = r),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('chip-G11-Usme')));
        await tester.pumpAndSettle();
        final sinG11 = conC15.where((b) => b.ruta != 'G11').toList();
        await tester.pumpWidget(
          _host(sinG11, enVivo: vivo, onVerDondeVa: (r) => pedida = r),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Ver dónde va'));
        expect(pedida, 'C15');
        await tester.pumpWidget(
          _host(
            conC15,
            enVivo: vivo,
            onVerDondeVa: (r) => pedida = r,
            mapa: const SizedBox(key: ValueKey('mapa'), height: 10),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('mapa')), findsOneWidget);
        expect(find.text('Ocultar mapa'), findsOneWidget);
        expect(tester.widget<Text>(grande()).data, '4');
      });

      for (final dark in [false, true]) {
        testWidgets('an unselected chip is outlined with controlBorder '
            '(dark: $dark)', (tester) async {
          await tester.pumpWidget(_host(conC15, enVivo: vivo, dark: dark));
          await tester.pumpAndSettle();
          final chip = find.byKey(const ValueKey('chip-B28-Portal Norte'));
          final caja = tester.widget<Container>(
            find.descendant(of: chip, matching: find.byType(Container)).first,
          );
          final borde = (caja.decoration! as BoxDecoration).border! as Border;
          expect(borde.top.color, tester.element(chip).ck.controlBorder);
        });
      }
    });

    testWidgets('a picked route that is gone falls back to live', (
      tester,
    ) async {
      final vivo = _enVivo(llegada('C15', 'Portal Suba', 4));
      await tester.pumpWidget(_host(buses, enVivo: vivo));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('chip-G11-Usme')));
      await tester.pumpAndSettle();
      await tester.pumpWidget(_host(const [], enVivo: vivo));
      await tester.pumpAndSettle();
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('proximo-minutos'))).data,
        '4',
      );
      expect(find.text('En vivo'), findsOneWidget);
    });

    testWidgets('live with no timetable still shows the panel', (tester) async {
      await tester.pumpWidget(
        _host(const [], enVivo: _enVivo(llegada('C15', 'Portal Suba', 9))),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('proximo-minutos'))).data,
        '9',
      );
      expect(
        find.textContaining('Sal a las', findRichText: true),
        findsOneWidget,
      );
    });

    for (final dark in [false, true]) {
      testWidgets('text scale 1.3 at 360 dp does not overflow (dark: $dark)', (
        tester,
      ) async {
        await tester.pumpWidget(
          _host(
            buses,
            enVivo: _enVivo(llegada('C15', 'Portal Suba', 12)),
            scale: 1.3,
            width: 360,
            dark: dark,
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('En vivo'), findsOneWidget);
      });
    }
  });
}
