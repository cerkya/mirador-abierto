import 'package:shared_preferences/shared_preferences.dart';

/// The last nearest or chosen stop, kept on the phone as its code only.
abstract interface class UltimaParadaStore {
  /// The code of the last stop shown, or null.
  String? get codigo;

  /// Keeps [codigo] as the last stop shown.
  Future<void> guardar(String codigo);
}

class PrefsUltimaParadaStore implements UltimaParadaStore {
  const PrefsUltimaParadaStore(this._preferences);

  static const _key = 'mirador.paraderos.ultima';

  final SharedPreferences _preferences;

  @override
  String? get codigo => _preferences.getString(_key);

  @override
  Future<void> guardar(String codigo) => _preferences.setString(_key, codigo);
}
