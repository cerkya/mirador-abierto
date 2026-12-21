import 'package:core/core.dart';
import 'package:flutter/foundation.dart';
import 'package:posthog_flutter/posthog_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// PostHog for the Mirador project. The token is the public client key passed
/// with `--dart-define=POSTHOG_KEY=<key>`; a build without it sends
/// nothing. No person profiles and no session replay:
/// events carry only PostHog's random anonymous id, which [reset] replaces.
class MiradorPosthog implements IAnalyticsSdk {
  /// Creates the SDK wrapper; [enabled] is false outside release builds and
  /// in builds without a token.
  const MiradorPosthog({this.enabled = kReleaseMode && _token != ''});

  static const _token = String.fromEnvironment('POSTHOG_KEY');
  static const _host = 'https://us.i.posthog.com';

  @override
  final bool enabled;

  @override
  Future<void> init() async {
    if (!enabled) return;
    final config = PostHogConfig(_token)
      ..host = _host
      ..captureApplicationLifecycleEvents = true
      ..personProfiles = PostHogPersonProfiles.never
      ..sessionReplay = false;
    try {
      await Posthog().setup(config);
    } catch (e) {
      debugPrint('[posthog] setup failed: $e');
    }
  }

  @override
  Future<void> identify(
    String userId, {
    Map<String, Object>? properties,
  }) async {}

  @override
  Future<void> capture(String event, {Map<String, Object>? properties}) =>
      _guard(() => Posthog().capture(eventName: event, properties: properties));

  @override
  Future<void> reset() => _guard(Posthog().reset);

  @override
  Future<void> optIn() => _guard(Posthog().optIn);

  @override
  Future<void> optOut() => _guard(Posthog().optOut);

  Future<void> _guard(Future<void> Function() call) async {
    if (!enabled) return;
    try {
      await call();
    } catch (e) {
      debugPrint('[posthog] call failed: $e');
    }
  }
}

/// [IPrefsService] over [SharedPreferences], for the consent gate.
class SharedPrefsService implements IPrefsService {
  /// Wraps [_prefs].
  SharedPrefsService(this._prefs);

  final SharedPreferences _prefs;

  @override
  Future<String?> getString(String key) async => _prefs.getString(key);

  @override
  Future<void> setString(String key, String value) =>
      _prefs.setString(key, value);

  @override
  Future<int?> getInt(String key) async => _prefs.getInt(key);

  @override
  Future<void> setInt(String key, int value) => _prefs.setInt(key, value);

  @override
  Future<bool?> getBool(String key) async => _prefs.getBool(key);

  @override
  Future<void> setBool(String key, bool value) => _prefs.setBool(key, value);

  @override
  Future<void> remove(String key) => _prefs.remove(key);
}
