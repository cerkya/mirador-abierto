import 'package:flutter_test/flutter_test.dart';
import 'package:mirador/src/hoy/pico_y_placa.dart';
import 'package:mirador/src/hoy/pico_y_placa_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  Future<PrefsPicoYPlacaStore> store(Map<String, Object> saved) async {
    SharedPreferences.setMockInitialValues(saved);
    return PrefsPicoYPlacaStore(await SharedPreferences.getInstance());
  }

  test('reads what installed apps already saved', () async {
    final s = await store({
      'mirador.pico_y_placa.reglas': '{"reglas":[]}',
      'mirador.pico_y_placa.vehiculo': 'taxi',
      'mirador.pico_y_placa.digito': 7,
    });
    expect(s.reglas, '{"reglas":[]}');
    expect(s.vehiculo, Vehiculo.taxi);
    expect(s.digito, 7);
    expect(s.primerDigito, isNull);
    expect(s.reglasDe('54001'), isNull);
  });

  test('the first digit is kept apart from the last one', () async {
    final s = await store({'mirador.pico_y_placa.digito': 7});
    await s.savePrimerDigito(3);
    expect(s.primerDigito, 3);
    expect(s.digito, 7);
    await s.saveDigito(null);
    expect(s.digito, isNull);
    expect(s.primerDigito, 3);
    await s.savePrimerDigito(null);
    expect(s.primerDigito, isNull);
  });

  test('another town\'s rules never land on the Bogotá key', () async {
    final s = await store({});
    await s.saveReglasDe('54001', 'cucuta');
    expect(s.reglasDe('54001'), 'cucuta');
    expect(s.reglas, isNull);
    await s.saveReglas('bogota');
    expect(s.reglas, 'bogota');
    expect(s.reglasDe('54001'), 'cucuta');
  });
}
