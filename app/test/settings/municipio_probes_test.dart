import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mirador/src/clinicas/clinicas_cubit.dart';
import 'package:mirador/src/obras/obras_cubit.dart';
import 'package:mirador/src/paraderos/geo.dart';
import 'package:mirador/src/settings/municipio.dart';
import 'package:mirador/src/settings/settings_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../clinicas/fakes.dart' show FakeClinicasApi;
import '../obras/fakes.dart' show FakeObrasApi, MemoryObrasSeguidasStore;

void main() {
  final filas =
      jsonDecode(File('assets/municipios.json').readAsStringSync())
          as List<Object?>;
  final municipios = Municipios.parse(
    File('assets/municipios.json').readAsStringSync(),
  );

  test('PASTO case-insensitive, accents off', () {
    expect(municipios.buscar('PASTO').first.nombre, 'Pasto');
  });
  test('santa fe de antioquia via common name', () {
    expect(municipios.buscar('santa fe de antioquia').first.codigo, '05042');
  });
  test('enye folds to n', () {
    expect(municipios.buscar('el penol'), isNotEmpty);
    expect(
      municipios.buscar('el peñol').map((m) => m.codigo),
      municipios.buscar('el penol').map((m) => m.codigo),
    );
  });
  test('empty and whitespace give nothing', () {
    expect(municipios.buscar(''), isEmpty);
    expect(municipios.buscar(' \t '), isEmpty);
  });

  test('nearest seat point wins, not the nearest big city', () {
    final soacha = filas.cast<List<Object?>>().singleWhere(
      (f) => f[1] == 'Soacha',
    );
    final lat = (soacha[3] as num).toDouble();
    final lon = (soacha[4] as num).toDouble();
    expect(municipios.cercano(GeoPoint(lat, lon)).nombre, 'Soacha');
    expect(
      municipios.cercano(GeoPoint(lat, lon + 0.02)).nombre,
      'Soacha',
      reason: 'closer to the Soacha seat than to the Bogotá seat',
    );
  });

  test('clinicas: whitespace-only municipio sends none', () async {
    final api = FakeClinicasApi();
    final cubit = ClinicasCubit(api);
    await cubit.buscar('hospital universitario', municipio: '   ');
    expect(api.buscadas, isNotEmpty);
    expect(api.buscadas.single.$2, isNull);
  });
  test('clinicas typed municipio goes through', () async {
    final api = FakeClinicasApi();
    final cubit = ClinicasCubit(api);
    await cubit.buscar('hospital universitario', municipio: 'Manizales');
    expect(api.buscadas.single, ('hospital universitario', 'Manizales'));
  });
  test('obras and plata get the same city string', () async {
    final api = FakeObrasApi();
    final cubit = ObrasCubit(api, MemoryObrasSeguidasStore());
    await cubit.buscar('Cali');
    expect(api.buscadas.single.$1, 'Cali');
    expect(api.platas.single, 'Cali');
  });

  test('wrong-shape stored list falls back to no choice', () async {
    SharedPreferences.setMockInitialValues({
      'mirador.municipio': <String>['76001', 'Santiago de Cali', 'Valle'],
    });
    final s = await SettingsStore(await SharedPreferences.getInstance()).read();
    expect(s.municipioElegido, isNull);
    expect(s.municipio.codigo, '11001');
    SharedPreferences.setMockInitialValues({
      'mirador.municipio': <String>[
        '76001',
        'Santiago de Cali',
        'Valle del Cauca',
        'Cali',
        'extra',
      ],
    });
    final s2 = await SettingsStore(
      await SharedPreferences.getInstance(),
    ).read();
    expect(s2.municipioElegido, isNull);
  });
  test('code plus names survive a round trip', () async {
    SharedPreferences.setMockInitialValues({});
    final store = SettingsStore(await SharedPreferences.getInstance());
    await store.saveMunicipio(
      const Municipio(
        codigo: '17001',
        nombre: 'Neiva',
        departamento: 'Huilo-Huilo',
      ),
    );
    final prefs = await SharedPreferences.getInstance();
    final read = await SettingsStore(prefs).read();
    expect(read.municipioElegido!.codigo, '17001');
    expect(read.municipioElegido!.nombre, 'Neiva');
    expect(read.municipioElegido!.departamento, 'Huilo-Huilo');
  });
}
