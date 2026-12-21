import 'dart:async';

import 'package:core/core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';

/// The Crashlytics calls the analytics consent drives.
abstract interface class CrashCollection {
  /// Turns collection on or off.
  Future<void> setCollectionEnabled(bool enabled);

  /// Drops the reports still stored on the phone.
  Future<void> deleteUnsentReports();

  /// Records an error.
  Future<void> recordError(
    Object error,
    StackTrace? stack, {
    required bool fatal,
  });

  /// Records a Flutter framework error.
  Future<void> recordFlutterError(FlutterErrorDetails details);
}

/// [CrashCollection] backed by Firebase Crashlytics.
class FirebaseCrashCollection implements CrashCollection {
  @override
  Future<void> setCollectionEnabled(bool enabled) =>
      FirebaseCrashlytics.instance.setCrashlyticsCollectionEnabled(enabled);

  @override
  Future<void> deleteUnsentReports() =>
      FirebaseCrashlytics.instance.deleteUnsentReports();

  @override
  Future<void> recordError(
    Object error,
    StackTrace? stack, {
    required bool fatal,
  }) => FirebaseCrashlytics.instance.recordError(error, stack, fatal: fatal);

  @override
  Future<void> recordFlutterError(FlutterErrorDetails details) =>
      FirebaseCrashlytics.instance.recordFlutterError(details);
}

/// Crash reporting under the same switch as analytics (D12): Crashlytics
/// collects only in a release build whose user said yes, and an error recorded
/// before that never reaches the SDK.
class CrashReporter {
  /// Creates a reporter that follows [_consent].
  CrashReporter(this._consent, this._crash, {required this._releaseMode});

  final IAnalyticsConsent _consent;
  final CrashCollection _crash;
  final bool _releaseMode;
  Future<void> _applied = Future.value();

  bool _allows(AnalyticsConsent? choice) =>
      _releaseMode && choice == AnalyticsConsent.granted;

  /// Applies the current choice and every later change, in order. Whenever
  /// collection is off, stored reports are deleted unsent.
  Future<void> followConsent() async {
    Future<void> apply(AnalyticsConsent? choice) async {
      final collect = _allows(choice);
      try {
        await _crash.setCollectionEnabled(collect);
        if (!collect) await _crash.deleteUnsentReports();
      } catch (e) {
        debugPrint('[crashlytics] applying the analytics consent failed: $e');
      }
    }

    Future<void> enqueue(AnalyticsConsent? choice) =>
        _applied = _applied.then((_) => apply(choice));

    _consent.changes.listen(enqueue);
    await enqueue(_consent.choice);
  }

  /// For [FlutterError.onError]. Without consent the error is only printed.
  void recordFlutterError(FlutterErrorDetails details) {
    if (!_allows(_consent.choice)) return FlutterError.presentError(details);
    unawaited(_crash.recordFlutterError(details));
  }

  /// For [PlatformDispatcher.onError]. Returns false without consent, so the
  /// engine handles the error as usual.
  bool recordUncaughtError(Object error, StackTrace stack) {
    if (!_allows(_consent.choice)) return false;
    unawaited(_crash.recordError(error, stack, fatal: true));
    return true;
  }

  /// Records an error the app caught and carried on from.
  void recordCaughtError(Object error, StackTrace stack) {
    if (!_allows(_consent.choice)) return;
    unawaited(_crash.recordError(error, stack, fatal: false));
  }
}
