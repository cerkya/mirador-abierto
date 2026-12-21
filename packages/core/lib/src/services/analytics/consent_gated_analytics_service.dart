import 'dart:async';

import '../prefs/i_prefs_service.dart';
import 'analytics_consent.dart';
import 'analytics_sdk.dart';
import 'i_analytics_service.dart';

/// Sends nothing to the SDK until the user grants analytics consent, and
/// stops again when it is withdrawn. Mirrors the web app: the choice is
/// stored under the same key, an unanswered prompt counts as not accepted, and the
/// signed-in user is identified as soon as consent arrives.
///
/// The SDK is never set up before consent, so its startup requests and
/// lifecycle events never leave the device either.
class ConsentGatedAnalyticsService
    implements IAnalyticsService, IAnalyticsConsent {
  /// Same key as the web PWA.
  static const consentKey = 'cerkya_consent_analytics';

  final IAnalyticsSdk _sdk;
  final IPrefsService _prefs;
  final _changes = StreamController<AnalyticsConsent?>.broadcast();

  AnalyticsConsent? _choice;
  bool _started = false;
  ({String userId, Map<String, Object>? properties})? _identity;

  ConsentGatedAnalyticsService(this._sdk, this._prefs);

  @override
  bool get enabled => _sdk.enabled;

  @override
  bool get available => _sdk.enabled;

  @override
  AnalyticsConsent? get choice => _choice;

  @override
  bool get collecting =>
      enabled && _started && _choice == AnalyticsConsent.granted;

  @override
  Stream<AnalyticsConsent?> get changes => _changes.stream;

  @override
  Future<void> init() async {
    if (!enabled) return;
    _choice = _parse(await _read());
    if (_choice == AnalyticsConsent.granted) await _start();
  }

  @override
  Future<void> grant() async {
    if (!enabled) return;
    await _store(AnalyticsConsent.granted);
    await _start();
    final identity = _identity;
    if (identity != null) {
      await _sdk.identify(identity.userId, properties: identity.properties);
    }
  }

  @override
  Future<void> deny() async {
    if (!enabled) return;
    await _store(AnalyticsConsent.denied);
    if (!_started) return;
    await _sdk.reset();
    await _sdk.optOut();
  }

  @override
  Future<void> identify(
    String userId, {
    Map<String, Object>? properties,
  }) async {
    _identity = (userId: userId, properties: properties);
    if (collecting) await _sdk.identify(userId, properties: properties);
  }

  @override
  Future<void> capture(String event, {Map<String, Object>? properties}) async {
    if (collecting) await _sdk.capture(event, properties: properties);
  }

  @override
  Future<void> reset() async {
    _identity = null;
    if (collecting) await _sdk.reset();
  }

  Future<void> _start() async {
    if (!_started) {
      await _sdk.init();
      _started = true;
    }
    await _sdk.optIn();
  }

  Future<void> _store(AnalyticsConsent choice) async {
    _choice = choice;
    _changes.add(choice);
    try {
      await _prefs.setString(consentKey, choice.name);
    } catch (_) {}
  }

  Future<String?> _read() async {
    try {
      return await _prefs.getString(consentKey);
    } catch (_) {
      return null;
    }
  }

  static AnalyticsConsent? _parse(String? value) => switch (value) {
    'granted' => AnalyticsConsent.granted,
    'denied' => AnalyticsConsent.denied,
    _ => null,
  };
}
