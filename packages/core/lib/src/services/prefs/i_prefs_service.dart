/// Plain key/value preferences for NON-secret values
/// (flags, cache timestamps, UI choices). Secrets go to
/// [ISecureStorageService] instead.
abstract class IPrefsService {
  Future<String?> getString(String key);
  Future<void> setString(String key, String value);

  Future<int?> getInt(String key);
  Future<void> setInt(String key, int value);

  Future<bool?> getBool(String key);
  Future<void> setBool(String key, bool value);

  Future<void> remove(String key);
}
