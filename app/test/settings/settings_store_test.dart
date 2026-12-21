import 'package:flutter_test/flutter_test.dart';
import 'package:mirador/src/settings/municipio.dart';
import 'package:mirador/src/settings/settings.dart';
import 'package:mirador/src/settings/settings_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  Future<SettingsStore> store([Map<String, Object> values = const {}]) async {
    SharedPreferences.setMockInitialValues(values);
    return SettingsStore(await SharedPreferences.getInstance());
  }

  test(
    'a fresh install follows the phone and has no auto read-aloud',
    () async {
      final s = await (await store()).read();
      expect(s.theme, ThemeChoice.auto);
      expect(s.textSize, TextSize.normal);
      expect(s.autoRead, isFalse);
    },
  );

  test('the install number is made once and kept', () async {
    final first = await (await store()).read();
    expect(
      first.installNumber,
      matches(RegExp(r'^[2-9A-HJ-NP-Z]{4}-[2-9A-HJ-NP-Z]{4}$')),
    );
    final prefs = await SharedPreferences.getInstance();
    final again = await SettingsStore(prefs).read();
    expect(again.installNumber, first.installNumber);
  });

  test('saved choices come back', () async {
    final s = await store();
    await s.saveTheme(ThemeChoice.dark);
    await s.saveTextSize(TextSize.max);
    await s.saveAutoRead(true);
    final prefs = await SharedPreferences.getInstance();
    final read = await SettingsStore(prefs).read();
    expect(read.theme, ThemeChoice.dark);
    expect(read.textSize, TextSize.max);
    expect(read.autoRead, isTrue);
  });

  test('an unknown saved value falls back to the default', () async {
    final s = await (await store({
      'mirador.theme': 'sepia',
      'mirador.text_size': 'huge',
    })).read();
    expect(s.theme, ThemeChoice.auto);
    expect(s.textSize, TextSize.normal);
  });

  test('a fresh install has not answered how the person moves', () async {
    final s = await (await store()).read();
    expect(s.movilidad, isNull);
    expect(s.respondioMovilidad, isFalse);
  });

  test('the movilidad choice is saved under mirador.movilidad', () async {
    final s = await store();
    await s.saveMovilidad({Movilidad.moto, Movilidad.bus});
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList('mirador.movilidad'), ['bus', 'moto']);
    final read = await SettingsStore(prefs).read();
    expect(read.movilidad, {Movilidad.bus, Movilidad.moto});
    expect(read.respondioMovilidad, isTrue);
  });

  test('answering none is an answer, not a missing value', () async {
    final s = await store();
    await s.saveMovilidad({});
    final prefs = await SharedPreferences.getInstance();
    final read = await SettingsStore(prefs).read();
    expect(read.movilidad, isEmpty);
    expect(read.respondioMovilidad, isTrue);
  });

  test('unknown movilidad names are dropped', () async {
    final s = await (await store({
      'mirador.movilidad': ['carro', 'cohete'],
    })).read();
    expect(s.movilidad, {Movilidad.carro});
  });

  test('a fresh install has not chosen a town and uses Bogotá', () async {
    final s = await (await store()).read();
    expect(s.municipioElegido, isNull);
    expect(s.municipio, Municipio.bogota);
    expect(s.municipio.codigo, '11001');
  });

  test('the chosen town is saved under mirador.municipio', () async {
    final s = await store();
    await s.saveMunicipio(cali);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList('mirador.municipio'), [
      '76001',
      'Santiago de Cali',
      'Valle del Cauca',
      'Cali',
    ]);
    final read = await SettingsStore(prefs).read();
    expect(read.municipioElegido, cali);
    expect(read.municipio, cali);
  });

  test('a malformed saved town falls back to Bogotá', () async {
    final s = await (await store({
      'mirador.municipio': ['76001'],
    })).read();
    expect(s.municipioElegido, isNull);
    expect(s.municipio, Municipio.bogota);
  });
}

const cali = Municipio(
  codigo: '76001',
  nombre: 'Santiago de Cali',
  departamento: 'Valle del Cauca',
  consulta: 'Cali',
);
