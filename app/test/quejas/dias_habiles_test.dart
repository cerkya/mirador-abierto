import 'package:flutter_test/flutter_test.dart';
import 'package:mirador/src/quejas/dias_habiles.dart';

DateTime d(int y, int m, int day) => DateTime(y, m, day);

void main() {
  test('Easter Sunday is computed for 2026 and 2027', () {
    expect(domingoDePascua(2026), d(2026, 4, 5));
    expect(domingoDePascua(2027), d(2027, 3, 28));
  });

  group('festivos de Colombia', () {
    test('2026 has the 18 national holidays', () {
      expect(festivosColombia(2026), [
        d(2026, 1, 1),
        d(2026, 1, 12),
        d(2026, 3, 23),
        d(2026, 4, 2),
        d(2026, 4, 3),
        d(2026, 5, 1),
        d(2026, 5, 18),
        d(2026, 6, 8),
        d(2026, 6, 15),
        d(2026, 6, 29),
        d(2026, 7, 20),
        d(2026, 8, 7),
        d(2026, 8, 17),
        d(2026, 10, 12),
        d(2026, 11, 2),
        d(2026, 11, 16),
        d(2026, 12, 8),
        d(2026, 12, 25),
      ]);
    });

    test('2027 has the 18 national holidays', () {
      expect(festivosColombia(2027), [
        d(2027, 1, 1),
        d(2027, 1, 11),
        d(2027, 3, 22),
        d(2027, 3, 25),
        d(2027, 3, 26),
        d(2027, 5, 1),
        d(2027, 5, 10),
        d(2027, 5, 31),
        d(2027, 6, 7),
        d(2027, 7, 5),
        d(2027, 7, 20),
        d(2027, 8, 7),
        d(2027, 8, 16),
        d(2027, 10, 18),
        d(2027, 11, 1),
        d(2027, 11, 15),
        d(2027, 12, 8),
        d(2027, 12, 25),
      ]);
    });
  });

  group('es día hábil', () {
    test('weekends and holidays are not business days', () {
      expect(esDiaHabil(d(2026, 11, 28)), isFalse);
      expect(esDiaHabil(d(2026, 11, 29)), isFalse);
      expect(esDiaHabil(d(2026, 11, 16)), isFalse);
      expect(esDiaHabil(d(2026, 11, 17)), isTrue);
    });
  });

  group('sumarDiasHabiles', () {
    test('counts from the first business day after filing', () {
      expect(sumarDiasHabiles(d(2026, 2, 6), 1), d(2026, 2, 9));
    });

    test('a filing on a Saturday starts on Monday', () {
      expect(sumarDiasHabiles(d(2026, 2, 7), 1), d(2026, 2, 9));
    });

    test('skips weekends and a Monday holiday', () {
      expect(sumarDiasHabiles(d(2026, 11, 10), 15), d(2026, 12, 2));
    });

    test('15 business days from 27 Nov 2026 skips the 8 Dec holiday', () {
      expect(sumarDiasHabiles(d(2026, 11, 27), 15), d(2026, 12, 21));
    });

    test('skips Holy Week Thursday and Friday', () {
      expect(sumarDiasHabiles(d(2026, 3, 30), 15), d(2026, 4, 22));
    });

    test('crosses the new year and its holidays', () {
      expect(sumarDiasHabiles(d(2026, 12, 21), 15), d(2027, 1, 14));
    });

    test('ignores the time of day', () {
      expect(
        sumarDiasHabiles(DateTime(2026, 11, 10, 23, 59), 15),
        d(2026, 12, 2),
      );
    });
  });

  group('diasHabilesEntre', () {
    test('counts business days after the start up to the end', () {
      expect(diasHabilesEntre(d(2026, 11, 27), d(2026, 12, 21)), 15);
      expect(diasHabilesEntre(d(2026, 11, 27), d(2026, 11, 27)), 0);
      expect(diasHabilesEntre(d(2026, 12, 2), d(2026, 11, 27)), 0);
    });
  });

  test('a date in words', () {
    expect(fechaEnPalabras(d(2026, 12, 21)), 'lunes 21 de diciembre de 2026');
    expect(fechaEnPalabras(d(2027, 1, 1)), 'viernes 1 de enero de 2027');
    expect(
      fechaEnPalabras(d(2026, 11, 29), conDia: false),
      '29 de noviembre de 2026',
    );
  });
}
