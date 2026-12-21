import 'package:shared_preferences/shared_preferences.dart';

import 'pico_y_placa.dart';

/// What the phone keeps for the pico y placa card: the last good rules of each
/// town and the person's own choice. None of it ever leaves the phone.
abstract interface class PicoYPlacaStore {
  /// The last Bogotá rules downloaded, as text, or null.
  String? get reglas;

  /// The last rules downloaded for the town with DIVIPOLA [municipio], other
  /// than Bogotá, as text, or null.
  String? reglasDe(String municipio);

  /// The vehicle the person chose, or null.
  Vehiculo? get vehiculo;

  /// The last digit of the plate the person typed, or null.
  int? get digito;

  /// The first digit of the plate the person typed, or null. It is never
  /// taken from [digito].
  int? get primerDigito;

  Future<void> saveReglas(String texto);

  Future<void> saveReglasDe(String municipio, String texto);

  Future<void> saveVehiculo(Vehiculo vehiculo);

  /// Keeps [digito], or forgets it when null.
  Future<void> saveDigito(int? digito);

  /// Keeps the first digit [digito], or forgets it when null.
  Future<void> savePrimerDigito(int? digito);
}

class PrefsPicoYPlacaStore implements PicoYPlacaStore {
  const PrefsPicoYPlacaStore(this._preferences);

  static const _reglasKey = 'mirador.pico_y_placa.reglas';
  static const _vehiculoKey = 'mirador.pico_y_placa.vehiculo';
  static const _digitoKey = 'mirador.pico_y_placa.digito';
  static const _primerDigitoKey = 'mirador.pico_y_placa.primer_digito';

  final SharedPreferences _preferences;

  @override
  String? get reglas => _preferences.getString(_reglasKey);

  @override
  Vehiculo? get vehiculo {
    final clave = _preferences.getString(_vehiculoKey);
    for (final v in Vehiculo.values) {
      if (v.clave == clave) return v;
    }
    return null;
  }

  @override
  String? reglasDe(String municipio) =>
      _preferences.getString('$_reglasKey.$municipio');

  @override
  int? get digito => _leerDigito(_digitoKey);

  @override
  int? get primerDigito => _leerDigito(_primerDigitoKey);

  int? _leerDigito(String key) {
    final digito = _preferences.getInt(key);
    return digito != null && digito >= 0 && digito <= 9 ? digito : null;
  }

  @override
  Future<void> saveReglasDe(String municipio, String texto) =>
      _preferences.setString('$_reglasKey.$municipio', texto);

  @override
  Future<void> saveReglas(String texto) =>
      _preferences.setString(_reglasKey, texto);

  @override
  Future<void> saveVehiculo(Vehiculo vehiculo) =>
      _preferences.setString(_vehiculoKey, vehiculo.clave);

  @override
  Future<void> saveDigito(int? digito) => _guardarDigito(_digitoKey, digito);

  @override
  Future<void> savePrimerDigito(int? digito) =>
      _guardarDigito(_primerDigitoKey, digito);

  Future<void> _guardarDigito(String key, int? digito) => digito == null
      ? _preferences.remove(key)
      : _preferences.setInt(key, digito);
}
