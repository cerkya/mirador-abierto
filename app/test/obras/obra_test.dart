import 'package:flutter_test/flutter_test.dart';
import 'package:mirador/src/obras/obra.dart';
import 'package:mirador/src/obras/obras_copy.dart';

import 'fakes.dart';

void main() {
  test('round-trips through JSON', () {
    expect(Obra.tryFromJson(puente.toJson()), puente);
    expect(Obra.tryFromJson(colegio.toJson()), colegio);
    expect(colegio.toJson().containsKey('valor'), isFalse);
  });

  test('skips entries without id or description and drops odd values', () {
    expect(Obra.tryFromJson({'objeto': 'X'}), isNull);
    expect(Obra.tryFromJson({'id': 'CO1.PCCNTR.1', 'objeto': ''}), isNull);
    expect(Obra.tryFromJson('nope'), isNull);
    expect(
      Obra.tryFromJson({
        'id': 'CO1.PCCNTR.1',
        'objeto': 'VÍA',
        'valor': -5,
        'pagado': '10',
        'estado': '',
      }),
      const Obra(id: 'CO1.PCCNTR.1', objeto: 'VÍA'),
    );
  });

  test('says how much of the value was paid', () {
    expect(puente.porcentajePagado, 25);
    expect(colegio.porcentajePagado, isNull);
    expect(
      const Obra(id: 'a', objeto: 'b', valor: 10, pagado: 30).porcentajePagado,
      100,
    );
  });

  test('reads a work as plain sentences', () {
    expect(obraLugar(puente), 'Ibagué, Tolima');
    expect(obraPlata(puente), r'Vale $1.000.000. Le han pagado el 25 %.');
    expect(
      obraFechas(puente),
      'Empezó el 1 feb. 2026. Termina el 15 dic. 2026.',
    );
    expect(obraPlata(colegio), isNull);
    expect(
      obraPlata(const Obra(id: 'a', objeto: 'b', valor: 900, pagado: 0)),
      r'Vale $900. El SECOP todavía no muestra pagos.',
    );
    expect(
      obraPlata(const Obra(id: 'a', objeto: 'b', valor: 900)),
      r'Vale $900.',
    );
    expect(
      obrasEncontradasMessage(2),
      'Encontramos 2 obras, las más recientes primero.',
    );
    expect(
      obrasEncontradasMessage(obrasMaximo),
      'Te mostramos las 50 más recientes. Escribe una palabra de la obra para '
      'encontrar la tuya.',
    );
    expect(obraFechas(colegio), isNull);
    expect(
      obraSpoken(colegio),
      'MEJORAMIENTO DEL COLEGIO SAN SIMÓN. Ibagué, Tolima. Estado: Modificado.',
    );
  });
}
