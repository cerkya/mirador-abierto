import 'package:flutter_test/flutter_test.dart';
import 'package:mirador/src/paraderos/paradero.dart';

import '../paraderos/fakes.dart';
import 'rutas_fakes.dart';

void main() {
  late ParaderosIndex index;

  setUpAll(() async => index = await rutasIndex());

  List<String> names(String query) => [
    for (final l in index.searchPlaces(query)) l.paradero.nombre,
  ];

  group('search on the phone', () {
    test('«iserra» gives one row with 3 paraderos and sends the lowest id', () {
      final found = index.searchPlaces('iserra');
      expect(found, hasLength(1));
      expect(found.single.paradero.id, 'zonal-001A00');
      expect(found.single.cuantos, 3);
    });

    test(
      'the live Iserra stops: six twins are one row, the other name its own',
      () async {
        final live = await parseParaderos(
          stopsBody(
            stops: [
              stopJson(
                'zonal-001B00',
                'C.C. Iserra 100',
                'zonal',
                4.688533,
                -74.064179,
                direccion: 'AC 100 - KR 54',
              ),
              stopJson(
                'zonal-001A00',
                'C.C. Iserra 100',
                'zonal',
                4.688400,
                -74.063971,
                direccion: 'AC 100 - KR 54',
              ),
              stopJson(
                'zonal-001C00',
                'C.C. Iserra 100',
                'zonal',
                4.688608,
                -74.064383,
                direccion: 'AC 100 - KR 54',
              ),
              stopJson(
                'zonal-136A02',
                'C.C. Iserra 100',
                'zonal',
                4.689043,
                -74.064420,
                direccion: 'AC 100 - TV 55',
              ),
              stopJson(
                'zonal-136B02',
                'C.C. Iserra 100',
                'zonal',
                4.689009,
                -74.064304,
                direccion: 'AC 100 - TV 55',
              ),
              stopJson(
                'zonal-136C02',
                'C.C. Iserra 100',
                'zonal',
                4.688839,
                -74.063713,
                direccion: 'AC 100 - TV 55',
              ),
              stopJson(
                'zonal-403A00',
                'Centro Comercial Iserra 100',
                'zonal',
                4.687755,
                -74.064576,
                direccion: 'AV. Suba - CL 98A',
              ),
            ],
          ),
        );

        final found = live.searchPlaces('iserra');

        expect(found, hasLength(2));
        final cc = found.firstWhere(
          (l) => l.paradero.nombre == 'C.C. Iserra 100',
        );
        expect(cc.cuantos, 6);
        expect(cc.paradero.id, 'zonal-001A00');
        final centro = found.firstWhere(
          (l) => l.paradero.nombre != 'C.C. Iserra 100',
        );
        expect(centro.paradero.id, 'zonal-403A00');
        expect(centro.cuantos, 1);
      },
    );

    test('the same name farther than 300 m is another row', () {
      final found = index.searchPlaces('alcazares');
      expect(found, hasLength(2));
      expect(found.map((l) => l.cuantos), [1, 1]);
    });

    test('accents fold both ways', () {
      expect(names('Alcázares'), names('alcazares'));
      expect(names('Alcázares'), isNotEmpty);
    });

    test('stations come before zonal stops', () {
      final found = index.searchPlaces('calle 72');
      expect(found.first.paradero.tipo, ParaderoTipo.troncal);
      expect(found.first.paradero.nombre, 'Calle 72');
      expect(
        found.map((l) => l.paradero.tipo),
        containsAllInOrder([ParaderoTipo.troncal, ParaderoTipo.zonal]),
      );
    });

    test('street words map to the file abbreviations, CL also AC', () {
      expect(names('calle 72 con 27'), contains('Pq. Alcázares'));
      expect(names('cl 72 - kr 27'), contains('Pq. Alcázares'));
      expect(names('carrera 27 # 72'), contains('Pq. Alcázares'));
      expect(names('cra 27'), contains('Pq. Alcázares'));
    });

    test('KR also matches AK', () {
      expect(names('carrera 14'), contains('Calle 72'));
    });

    test('a street word still matches a name word', () {
      expect(names('calle'), contains('Calle 72'));
    });

    test('every typed word must start a word: 127 finds 127A, not 1127', () {
      expect(names('127'), contains('Calle 127A'));
      expect(names('127'), isNot(contains('Barrio 1127')));
      expect(names('serra'), isEmpty);
    });

    test('at most 8 rows', () {
      expect(index.searchPlaces('parada'), hasLength(8));
    });

    test('an empty query or only filler words finds nothing', () {
      expect(index.searchPlaces('   '), isEmpty);
      expect(index.searchPlaces('con # -'), isEmpty);
    });
  });

  group('twins', () {
    test('a stop is the twin of itself and of a same-name stop nearby', () {
      final iserra = [
        for (final p in index.paraderos)
          if (p.nombre == 'C.C. Iserra 100') p,
      ];
      expect(sonGemelos(iserra[0], iserra[1]), isTrue);
      expect(sonGemelos(iserra[0], iserra[0]), isTrue);
      final alcazares = [
        for (final p in index.paraderos)
          if (p.nombre == 'Pq. Alcázares') p,
      ];
      expect(sonGemelos(alcazares[0], alcazares[1]), isFalse);
    });
  });

  test(
    'when one side of the road matches, the lowest id is still sent',
    () async {
      final twins = await parseParaderos(
        stopsBody(
          stops: [
            stopJson(
              'zonal-9B',
              'Pq. Uno',
              'zonal',
              4.6,
              -74.1,
              direccion: 'CL 1',
            ),
            stopJson(
              'zonal-9A',
              'Pq. Uno',
              'zonal',
              4.6005,
              -74.1,
              direccion: 'CL 2',
            ),
          ],
        ),
      );
      final found = twins.searchPlaces('calle 1');
      expect(found.single.paradero.id, 'zonal-9A');
      expect(found.single.cuantos, 2);
    },
  );

  test(
    'a short query over a city-sized file stays on the phone and quick',
    () async {
      final big = await parseParaderos(
        stopsBody(
          stops: [
            for (var i = 0; i < 8000; i++)
              stopJson(
                'zonal-${i.toString().padLeft(5, '0')}',
                'Parada ${i ~/ 2}',
                i % 10 == 0 ? 'troncal' : 'zonal',
                4.5 + (i ~/ 2) * 0.01,
                -74.1 + (i % 2) * 0.001,
                direccion: 'CL ${(i ~/ 2) % 200} - KR ${i % 90}',
              ),
          ],
        ),
      );
      big.searchPlaces('x');
      final watch = Stopwatch()..start();
      for (final q in ['c', 'calle', 'calle 1', 'cl 12 con kr 3']) {
        expect(big.searchPlaces(q).length, lessThanOrEqualTo(8));
      }
      watch.stop();
      expect(watch.elapsedMilliseconds, lessThan(1500));
      expect(
        big
            .searchPlaces('parada 3999')
            .firstWhere((l) => l.paradero.nombre == 'Parada 3999')
            .cuantos,
        2,
      );
    },
  );

  test('the stops sample keeps its existing search', () async {
    final sample = await sampleIndex();
    expect(sample.searchStations('chile').single.id, 'troncal-07103');
  });
}
