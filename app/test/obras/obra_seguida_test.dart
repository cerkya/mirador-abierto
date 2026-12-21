import 'package:flutter_test/flutter_test.dart';
import 'package:mirador/src/obras/obra.dart';
import 'package:mirador/src/obras/obra_seguida.dart';

import 'fakes.dart';

void main() {
  test('lists only the changes a citizen cares about', () {
    const antes = Obra(
      id: 'CO1.PCCNTR.1',
      objeto: 'PUENTE VIEJO',
      estado: 'Aprobado',
      valor: 900000,
      contratista: 'OTRA SAS',
    );
    expect(cambiosEntre(antes, puente), [
      'Estado: antes «Aprobado», ahora «En ejecución».',
      r'Valor: antes $900.000, ahora $1.000.000.',
      r'Pagado: antes sin dato, ahora $250.000.',
      'Fecha de fin: antes sin fecha, ahora 15 dic. 2026.',
    ]);
    expect(cambiosEntre(puente, puente), isEmpty);
  });

  test('round-trips through JSON with the state last seen', () {
    const seguida = ObraSeguida(
      actual: puente,
      vista: Obra(id: 'CO1.PCCNTR.1', objeto: 'PUENTE', estado: 'Aprobado'),
    );
    expect(ObraSeguida.tryFromJson(seguida.toJson()), seguida);
    expect(seguida.vistaAhora, const ObraSeguida.nueva(puente));
    expect(
      ObraSeguida.tryFromJson({...puente.toJson(), 'vista': colegio.toJson()}),
      const ObraSeguida.nueva(puente),
    );
  });
}
