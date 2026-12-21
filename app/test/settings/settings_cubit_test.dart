import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mirador/src/settings/municipio.dart';
import 'package:mirador/src/settings/settings.dart';
import 'package:mirador/src/settings/settings_cubit.dart';
import 'package:mirador/src/settings/settings_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late SettingsStore store;

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      'mirador.install_number': 'ABCD-2345',
    });
    store = SettingsStore(await SharedPreferences.getInstance());
  });

  blocTest<SettingsCubit, SettingsState>(
    'load reads what was saved',
    build: () => SettingsCubit(store),
    act: (c) => c.load(),
    expect: () => [
      const SettingsState(loaded: true, installNumber: 'ABCD-2345'),
    ],
  );

  blocTest<SettingsCubit, SettingsState>(
    'changing theme, text size and auto read-aloud emits and saves each',
    build: () => SettingsCubit(store),
    act: (c) async {
      await c.setTheme(ThemeChoice.light);
      await c.setTextSize(TextSize.large);
      await c.setAutoRead(true);
    },
    expect: () => [
      const SettingsState(theme: ThemeChoice.light),
      const SettingsState(theme: ThemeChoice.light, textSize: TextSize.large),
      const SettingsState(
        theme: ThemeChoice.light,
        textSize: TextSize.large,
        autoRead: true,
      ),
    ],
    verify: (_) async {
      final saved = await store.read();
      expect(saved.theme, ThemeChoice.light);
      expect(saved.textSize, TextSize.large);
      expect(saved.autoRead, isTrue);
    },
  );

  blocTest<SettingsCubit, SettingsState>(
    'setMovilidad emits the choice and saves it',
    build: () => SettingsCubit(store),
    act: (c) => c.setMovilidad({Movilidad.bici, Movilidad.pie}),
    expect: () => [
      const SettingsState(movilidad: {Movilidad.bici, Movilidad.pie}),
    ],
    verify: (_) async {
      final saved = await store.read();
      expect(saved.movilidad, {Movilidad.bici, Movilidad.pie});
    },
  );

  test('moves reads the profile and is false before it is answered', () {
    const empty = SettingsState();
    expect(empty.moves(Movilidad.bus), isFalse);
    const answered = SettingsState(movilidad: {Movilidad.carro});
    expect(answered.moves(Movilidad.carro), isTrue);
    expect(answered.moves(Movilidad.bus), isFalse);
  });

  test('text sizes match the design: 88 %, phone, 125, 150 and 200 %', () {
    expect(TextSize.values.map((t) => t.factor), [0.88, null, 1.25, 1.5, 2.0]);
  });

  test('choosing a town emits it and keeps it for the next start', () async {
    final cubit = SettingsCubit(store);
    await cubit.load();
    expect(cubit.state.municipio, Municipio.bogota);
    const medellin = Municipio(
      codigo: '05001',
      nombre: 'Medellín',
      departamento: 'Antioquia',
    );
    await cubit.setMunicipio(medellin);
    expect(cubit.state.municipioElegido, medellin);
    expect(cubit.state.municipio.consulta, 'Medellín');
    final again = SettingsCubit(
      SettingsStore(await SharedPreferences.getInstance()),
    );
    await again.load();
    expect(again.state.municipio, medellin);
    await cubit.close();
    await again.close();
  });
}
