import 'package:core/core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mirador/src/analitica/crash_reporter.dart';

import 'fakes.dart';

void main() {
  late ConsentGatedAnalyticsService consent;
  late RecordingCrash crash;

  setUp(() async {
    consent = gate();
    await consent.init();
    crash = RecordingCrash();
  });

  test(
    'without an answer Crashlytics stays off and old reports are deleted',
    () async {
      await CrashReporter(consent, crash, releaseMode: true).followConsent();
      expect(crash.collecting, [false]);
      expect(crash.deletedUnsent, 1);
    },
  );

  test('yes turns Crashlytics on, no turns it off again', () async {
    await CrashReporter(consent, crash, releaseMode: true).followConsent();
    await consent.grant();
    await consent.deny();
    await pumpEventQueue();
    expect(crash.collecting, [false, true, false]);
  });

  test('a debug build never collects, even after yes', () async {
    await consent.grant();
    await CrashReporter(consent, crash, releaseMode: false).followConsent();
    expect(crash.collecting, [false]);
  });

  test('errors reach Crashlytics only after yes', () async {
    final reporter = CrashReporter(consent, crash, releaseMode: true);
    expect(
      reporter.recordUncaughtError(StateError('a'), StackTrace.empty),
      isFalse,
    );
    reporter.recordCaughtError(StateError('b'), StackTrace.empty);
    expect(crash.errors, isEmpty);

    await consent.grant();
    expect(
      reporter.recordUncaughtError(StateError('c'), StackTrace.empty),
      isTrue,
    );
    reporter.recordFlutterError(
      FlutterErrorDetails(exception: StateError('d')),
    );
    await pumpEventQueue();
    expect(crash.errors.map((e) => (e as StateError).message), ['c', 'd']);
  });
}
