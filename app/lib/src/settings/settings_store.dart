import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

import 'municipio.dart';
import 'settings.dart';

class SettingsStore {
  SettingsStore(this._prefs, {Random? random})
    : _random = random ?? Random.secure();

  static const _theme = 'mirador.theme';
  static const _textSize = 'mirador.text_size';
  static const _autoRead = 'mirador.auto_read';
  static const _movilidad = 'mirador.movilidad';
  static const _municipio = 'mirador.municipio';
  static const _municipioDescartado = 'mirador.municipio_descartado';
  static const _installNumber = 'mirador.install_number';
  static const _alphabet = '23456789ABCDEFGHJKLMNPQRSTUVWXYZ';

  final SharedPreferences _prefs;
  final Random _random;

  Future<SettingsState> read() async => SettingsState(
    loaded: true,
    theme:
        _byName(ThemeChoice.values, _prefs.getString(_theme)) ??
        ThemeChoice.auto,
    textSize:
        _byName(TextSize.values, _prefs.getString(_textSize)) ??
        TextSize.normal,
    autoRead: _prefs.getBool(_autoRead) ?? false,
    installNumber: await _installNumberOrNew(),
    movilidad: _readMovilidad(),
    municipioElegido: _readMunicipio(),
    municipioDescartado: _prefs.getString(_municipioDescartado),
  );

  Municipio? _readMunicipio() {
    final partes = _prefs.getStringList(_municipio);
    if (partes == null || partes.length != 4) return null;
    return Municipio(
      codigo: partes[0],
      nombre: partes[1],
      departamento: partes[2],
      consulta: partes[3],
    );
  }

  Future<void> saveMunicipio(Municipio value) => _prefs.setStringList(
    _municipio,
    [value.codigo, value.nombre, value.departamento, value.consulta],
  );

  Future<void> saveMunicipioDescartado(String codigo) =>
      _prefs.setString(_municipioDescartado, codigo);

  Set<Movilidad>? _readMovilidad() {
    final names = _prefs.getStringList(_movilidad);
    if (names == null) return null;
    return {
      for (final how in Movilidad.values)
        if (names.contains(how.name)) how,
    };
  }

  Future<void> saveTheme(ThemeChoice value) =>
      _prefs.setString(_theme, value.name);

  Future<void> saveTextSize(TextSize value) =>
      _prefs.setString(_textSize, value.name);

  Future<void> saveAutoRead(bool value) => _prefs.setBool(_autoRead, value);

  Future<void> saveMovilidad(Set<Movilidad> value) =>
      _prefs.setStringList(_movilidad, [
        for (final how in Movilidad.values)
          if (value.contains(how)) how.name,
      ]);

  Future<String> _installNumberOrNew() async {
    final saved = _prefs.getString(_installNumber);
    if (saved != null) return saved;
    String part() => List.generate(
      4,
      (_) => _alphabet[_random.nextInt(_alphabet.length)],
    ).join();
    final made = '${part()}-${part()}';
    await _prefs.setString(_installNumber, made);
    return made;
  }

  static T? _byName<T extends Enum>(List<T> values, String? name) {
    for (final v in values) {
      if (v.name == name) return v;
    }
    return null;
  }
}
