import 'package:flutter_test/flutter_test.dart';
import 'package:mirador/src/analitica/analitica_cubit.dart';

import 'fakes.dart';

void main() {
  test('nothing reaches PostHog until the person says yes', () async {
    final sdk = RecordingSdk();
    final consent = gate(sdk: sdk);
    await consent.init();
    await consent.capture('tab_opened', properties: {'tab': 'revisar'});
    expect(sdk.calls, isEmpty);
    expect(sdk.events, isEmpty);
  });

  test(
    'yes starts PostHog and sends events; no resets the id and stops',
    () async {
      final sdk = RecordingSdk();
      final consent = gate(sdk: sdk);
      await consent.init();
      await consent.grant();
      await consent.capture('tab_opened', properties: {'tab': 'revisar'});
      await consent.deny();
      await consent.capture('tab_opened', properties: {'tab': 'quejas'});
      expect(sdk.calls, ['init', 'optIn', 'reset', 'optOut']);
      expect(sdk.events.map((e) => e.$1), ['tab_opened']);
      expect(sdk.events.single.$2, {'tab': 'revisar'});
    },
  );

  test('a saved yes starts PostHog on the next launch', () async {
    final sdk = RecordingSdk();
    final consent = gate(
      sdk: sdk,
      saved: {'cerkya_consent_analytics': 'granted'},
    );
    await consent.init();
    expect(sdk.calls, ['init', 'optIn']);
  });

  test('the switch starts off and follows the choice', () async {
    final consent = gate();
    await consent.init();
    final cubit = AnaliticaCubit(consent);
    expect(cubit.state, const AnaliticaState(available: true, on: false));
    await cubit.set(true);
    expect(cubit.state.on, isTrue);
    await cubit.set(false);
    expect(cubit.state.on, isFalse);
    await cubit.close();
  });

  test('without PostHog the switch is not offered', () async {
    final consent = gate(sdk: RecordingSdk(enabled: false));
    await consent.init();
    final cubit = AnaliticaCubit(consent);
    expect(cubit.state.available, isFalse);
    await cubit.close();
  });
}
