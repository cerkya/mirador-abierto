import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mirador/src/medicinas/medicina_models.dart';

import 'fixtures.dart';

void main() {
  late MedicinaIndex index;

  setUp(() => index = sampleIndex());

  List<String> names(String q) => [
    for (final m in index.search(q).items) m.producto,
  ];

  group('name search', () {
    test('ignores accents and case', () {
      const expected = ['ACETAMINOFÉN MK 500 MG'];
      expect(names('acetaminofen'), expected);
      expect(names('ACETAMINOFÉN'), expected);
      expect(names('  AcetaminofeN mk '), expected);
    });

    test('finds a product typed with an accent the catalog lacks', () {
      expect(names('losartán'), ['LOSARTÁN POTÁSICO 50 MG TABLETAS']);
    });

    test('needs every word and matches the start of words', () {
      expect(names('losartan 50'), ['LOSARTÁN POTÁSICO 50 MG TABLETAS']);
      expect(names('losartan cafeina'), isEmpty);
      expect(names('sartan'), isEmpty);
    });
  });

  group('active ingredient search', () {
    test('finds a product by one of its ingredients', () {
      expect(names('cafeina'), ['CAFIASPIRINA']);
      expect(names('ácido acetilsalicílico'), ['CAFIASPIRINA']);
    });
  });

  group('registro search', () {
    const expected = ['LOSARTÁN POTÁSICO 50 MG TABLETAS'];

    test('ignores spaces, dots, dashes and case', () {
      expect(names('2019M-0012345-R1'), expected);
      expect(names('2019m 0012345 r1'), expected);
      expect(names('2019M.0012345.R1'), expected);
      expect(names('invima 2019m-0012345-r1'), expected);
    });

    test('finds a registro written without the INVIMA prefix or suffix', () {
      expect(names('2019M0012345'), expected);
    });

    test('matches a registro with a space before the renewal suffix', () {
      final spaced = sampleIndex(
        items: [
          {...raroJson, 'registro': 'INVIMA 2015M-0003434 R1'},
          {
            ...raroJson,
            'registro': 'INVIMA 2015M-0003434-R1',
            'producto': 'OTRO',
          },
        ],
      );
      for (final q in [
        '2015M-0003434-R1',
        '2015m 0003434 r1',
        'INVIMA 2015M-0003434-R1',
      ]) {
        expect(spaced.search(q).total, 2, reason: q);
      }
    });

    test('a word is never taken for a registro', () {
      expect(index.search('raro').items.single.producto, 'PRODUCTO RARO');
    });
  });

  group('result list', () {
    test('lists vigente products first and caps the list', () {
      final many = [
        for (var i = 0; i < 30; i++)
          {
            ...losartanJson,
            'registro': 'INVIMA 2019M-00${100 + i}-R1',
            'producto': 'LOSARTAN ${i.toString().padLeft(2, '0')}',
            'estado': i == 0 ? 'vencido' : 'vigente',
          },
      ];
      final big = sampleIndex(items: many);
      final result = big.search('losartan');
      expect(result.total, 30);
      expect(result.items, hasLength(20));
      expect(result.items.first.producto, 'LOSARTAN 01');
      expect(
        result.items.any((m) => m.estado == MedicinaEstado.vencido),
        isFalse,
      );
    });

    test('an empty search finds nothing', () {
      expect(index.search('   ').items, isEmpty);
    });
  });

  group('parsing', () {
    test('reads every field of an item', () {
      final m = index.search('losartan').items.single;
      expect(m.registro, 'INVIMA 2019M-0012345-R1');
      expect(m.titular, 'LABORATORIOS GENFAR S.A.');
      expect(m.estado, MedicinaEstado.vigente);
      expect(m.vence, DateTime(2097, 3, 12));
      expect(m.principios, ['LOSARTAN POTASICO']);
      expect(m.forma, 'TABLETA');
      expect(m.via, 'ORAL');
      expect(m.presentaciones, hasLength(2));
      expect(index.generado, DateTime(2026, 11, 29));
    });

    test('unknown states read as otro and a missing date as null', () {
      final m = index.search('raro').items.single;
      expect(m.estado, MedicinaEstado.otro);
      expect(m.vence, isNull);
    });

    test('skips items without a registro or product', () {
      final dirty = sampleIndex(
        items: [
          losartanJson,
          {'producto': 'SIN REGISTRO'},
          {'registro': 'INVIMA 1'},
        ],
      );
      expect(dirty.items, hasLength(1));
    });

    test('reads a gzip body as well as plain JSON', () {
      final gzipped = Uint8List.fromList(
        gzip.encode(utf8.encode(jsonEncode({'items': sampleItems}))),
      );
      expect(parseCatalog(gzipped).items, hasLength(4));
    });

    test('rejects a body that is not a catalog', () {
      expect(
        () => parseCatalog(Uint8List.fromList(utf8.encode('[]'))),
        throwsFormatException,
      );
    });

    test('parses off the UI thread with compute', () async {
      final parsed = await compute(parseCatalog, catalogBytes(sampleItems));
      expect(parsed.items, hasLength(4));
      expect(parsed.search('cafeina').items, hasLength(1));
    });
  });

  group('copy helpers', () {
    test('formats a date in Spanish', () {
      expect(fechaLarga(DateTime(2027, 3, 12)), '12 de marzo de 2027');
      expect(fechaLarga(DateTime(2023, 5, 1)), '1 de mayo de 2023');
    });
  });
}
