import 'package:flutter_test/flutter_test.dart';
import 'package:mirador/src/medicinas/medicina_copy.dart';
import 'package:mirador/src/medicinas/medicina_models.dart';

import 'fixtures.dart';

void main() {
  Medicina item(Map<String, Object?> json) =>
      sampleIndex(items: [json]).items.single;

  test('vigente reads as valid with the expiry date', () {
    final v = item(losartanJson).veredicto;
    expect(v, MedicinaVeredicto.vigente);
    expect(v.chip, 'Todo en orden');
    expect(v.title, 'Registro INVIMA vigente');
    expect(item(losartanJson).body, 'Vence en 12 de marzo de 2097.');
  });

  test('vigente whose date has passed reads as expired', () {
    final m = item({...losartanJson, 'vence': '2020-01-15'});
    expect(m.veredicto, MedicinaVeredicto.vencido);
    expect(
      m.body,
      'Venció el 15 de enero de 2020. Habla con tu farmacéutico antes de usarlo.',
    );
  });

  test('vigente without a date still says it is valid', () {
    final m = item({...losartanJson, 'vence': null});
    expect(m.body, 'El INVIMA lo tiene como vigente.');
  });

  test('vencido warns that the registro is not vigente', () {
    final m = item(cafiaspirinaJson);
    expect(m.veredicto, MedicinaVeredicto.vencido);
    expect(m.veredicto.chip, 'Ten cuidado');
    expect(m.veredicto.title, 'Su registro INVIMA no está vigente');
    expect(
      m.body,
      'Venció el 1 de mayo de 2023. Habla con tu farmacéutico antes de usarlo.',
    );
  });

  test('vencido without a date does not invent one', () {
    final m = item({...cafiaspirinaJson, 'vence': null});
    expect(
      m.body,
      'Su registro está vencido. Habla con tu farmacéutico antes de usarlo.',
    );
  });

  test('otro warns that the registro is not vigente', () {
    final m = item(raroJson);
    expect(m.veredicto, MedicinaVeredicto.otro);
    expect(m.veredicto.chip, 'Ten cuidado');
    expect(m.veredicto.title, 'Su registro INVIMA no está vigente');
    expect(
      m.body,
      'El INVIMA no lo tiene como vigente. Habla con tu farmacéutico antes de usarlo.',
    );
  });

  test('not found says so and asks to check the spelling', () {
    expect(MedicinaVeredicto.noEncontrado.chip, 'Revisa el nombre');
    expect(
      MedicinaVeredicto.noEncontrado.title,
      'No encontramos este registro',
    );
    expect(
      noEncontradoBody('losartn'),
      'No encontramos “losartn” en la lista del INVIMA. ¿Está bien escrito? '
      'Prueba con otro nombre o con el número de registro.',
    );
  });

  test('every verdict has a spoken form with title and body', () {
    expect(
      item(losartanJson).spoken,
      'Registro INVIMA vigente. Vence en 12 de marzo de 2097.',
    );
    expect(
      item(raroJson).spoken,
      'Su registro INVIMA no está vigente. El INVIMA no lo tiene como vigente. '
      'Habla con tu farmacéutico antes de usarlo.',
    );
  });
}
