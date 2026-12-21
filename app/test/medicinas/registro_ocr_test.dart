import 'package:flutter_test/flutter_test.dart';
import 'package:mirador/src/medicinas/registro_ocr.dart';

void main() {
  test('reads a registro printed on a box', () {
    expect(
      registrosEnTexto(
        'LOSARTÁN 50 mg\nReg. San. INVIMA 2019M-0012345-R1\nLote 123',
      ),
      ['2019M-0012345-R1'],
    );
  });

  test('reads a registro without the renewal suffix', () {
    expect(registrosEnTexto('INVIMA 2008M-0007777'), ['2008M-0007777']);
  });

  test('joins a registro split by spaces, dots or a line break', () {
    expect(registrosEnTexto('INVIMA 2019 M - 0012345\n- R1'), [
      '2019M-0012345-R1',
    ]);
    expect(registrosEnTexto('2020M.0001111.R2'), ['2020M-0001111-R2']);
  });

  test('fixes the letters text recognition confuses with digits', () {
    expect(registrosEnTexto('INVIMA 2O19M-OO1234S-Rl'), isEmpty);
    expect(registrosEnTexto('INVIMA 2O19M-OO12345-Rl'), ['2019M-0012345-R1']);
  });

  test('returns every distinct registro once, in reading order', () {
    expect(
      registrosEnTexto(
        '2019M-0012345-R1 y 2015M-0003333-R1 y 2019M-0012345-R1',
      ),
      ['2019M-0012345-R1', '2015M-0003333-R1'],
    );
  });

  test('ignores text with no registro', () {
    expect(registrosEnTexto('Lote 2026 Vence 12/2027 Tel 3001234567'), isEmpty);
    expect(registrosEnTexto(''), isEmpty);
  });
}
