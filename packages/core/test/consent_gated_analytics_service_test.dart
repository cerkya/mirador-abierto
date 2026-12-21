import 'package:core/core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

class _RecordingSdk implements IAnalyticsSdk {
  _RecordingSdk({this.enabled = true});

  @override
  final bool enabled;

  final calls = <String>[];

  @override
  Future<void> init() async => calls.add('init');

  @override
  Future<void> optIn() async => calls.add('optIn');

  @override
  Future<void> optOut() async => calls.add('optOut');

  @override
  Future<void> identify(
    String userId, {
    Map<String, Object>? properties,
  }) async => calls.add('identify:$userId');

  @override
  Future<void> capture(String event, {Map<String, Object>? properties}) async =>
      calls.add('capture:$event');

  @override
  Future<void> reset() async => calls.add('reset');
}

class _MemoryPrefs implements IPrefsService {
  final values = <String, Object>{};

  @override
  Future<String?> getString(String key) async => values[key] as String?;

  @override
  Future<void> setString(String key, String value) async => values[key] = value;

  @override
  Future<int?> getInt(String key) async => values[key] as int?;

  @override
  Future<void> setInt(String key, int value) async => values[key] = value;

  @override
  Future<bool?> getBool(String key) async => values[key] as bool?;

  @override
  Future<void> setBool(String key, bool value) async => values[key] = value;

  @override
  Future<void> remove(String key) async => values.remove(key);
}

void main() {
  late _RecordingSdk sdk;
  late _MemoryPrefs prefs;

  setUp(() {
    sdk = _RecordingSdk();
    prefs = _MemoryPrefs();
  });

  Future<ConsentGatedAnalyticsService> boot() async {
    final service = ConsentGatedAnalyticsService(sdk, prefs);
    await service.init();
    return service;
  }

  test('sends nothing and never sets up the SDK before consent', () async {
    final service = await boot();

    await service.identify('u1');
    await service.capture('login_started');
    await service.reset();

    expect(service.choice, isNull);
    expect(service.collecting, isFalse);
    expect(sdk.calls, isEmpty);
    expect(prefs.values, isEmpty);
  });

  test(
    'after accept it sets up, opts in, replays identity and captures',
    () async {
      final service = await boot();
      await service.identify('u1');

      await service.grant();
      await service.capture('login_started');

      expect(service.choice, AnalyticsConsent.granted);
      expect(service.collecting, isTrue);
      expect(sdk.calls, [
        'init',
        'optIn',
        'identify:u1',
        'capture:login_started',
      ]);
      expect(prefs.values, {
        ConsentGatedAnalyticsService.consentKey: 'granted',
      });
    },
  );

  test('after revoke it resets, opts out and stops capturing', () async {
    final service = await boot();
    await service.grant();
    sdk.calls.clear();

    await service.deny();
    await service.capture('login_started');
    await service.identify('u1');

    expect(service.choice, AnalyticsConsent.denied);
    expect(service.collecting, isFalse);
    expect(sdk.calls, ['reset', 'optOut']);
    expect(prefs.values, {ConsentGatedAnalyticsService.consentKey: 'denied'});
  });

  test('a denial before any setup never touches the SDK', () async {
    final service = await boot();

    await service.deny();
    await service.capture('login_started');

    expect(sdk.calls, isEmpty);
    expect(prefs.values, {ConsentGatedAnalyticsService.consentKey: 'denied'});
  });

  test('a granted choice survives a restart and opts back in', () async {
    await (await boot()).grant();
    sdk = _RecordingSdk();

    final restarted = await boot();
    await restarted.capture('app_opened');

    expect(restarted.choice, AnalyticsConsent.granted);
    expect(sdk.calls, ['init', 'optIn', 'capture:app_opened']);
  });

  test('a denied choice survives a restart and keeps the SDK off', () async {
    await (await boot()).deny();
    sdk = _RecordingSdk();

    final restarted = await boot();
    await restarted.capture('app_opened');

    expect(restarted.choice, AnalyticsConsent.denied);
    expect(sdk.calls, isEmpty);
  });

  test('revoke, restart and accept again opts the SDK back in', () async {
    final first = await boot();
    await first.grant();
    await first.deny();
    sdk = _RecordingSdk();

    final restarted = await boot();
    await restarted.grant();
    await restarted.capture('login_started');

    expect(sdk.calls, ['init', 'optIn', 'capture:login_started']);
  });

  test('reset forgets the identity replayed on a later accept', () async {
    final service = await boot();
    await service.identify('u1');
    await service.reset();

    await service.grant();

    expect(sdk.calls, ['init', 'optIn']);
  });

  test('changes emits every new choice', () async {
    final service = await boot();
    final seen = <AnalyticsConsent?>[];
    final sub = service.changes.listen(seen.add);

    await service.grant();
    await service.deny();
    await pumpEventQueue();
    await sub.cancel();

    expect(seen, [AnalyticsConsent.granted, AnalyticsConsent.denied]);
  });

  test(
    'without a built-in key it is unavailable and ignores a grant',
    () async {
      sdk = _RecordingSdk(enabled: false);
      final service = await boot();

      await service.grant();
      await service.capture('login_started');

      expect(service.available, isFalse);
      expect(service.collecting, isFalse);
      expect(sdk.calls, isEmpty);
    },
  );

  test('screen views follow consent', () async {
    final service = await boot();
    final route = PageRouteBuilder<void>(
      settings: const RouteSettings(name: '/inicio'),
      pageBuilder: (_, _, _) => const SizedBox(),
    );

    expect(allowsScreenView(service, route), isFalse);
    await service.grant();
    expect(allowsScreenView(service, route), isTrue);
    expect(allowsScreenView(service, null), isFalse);
    await service.deny();
    expect(allowsScreenView(service, route), isFalse);
  });
}
