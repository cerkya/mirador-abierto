import 'package:core/core.dart';
import 'package:flutter/foundation.dart';
import 'package:mirador/src/analitica/crash_reporter.dart';

class RecordingSdk implements IAnalyticsSdk {
  RecordingSdk({this.enabled = true});

  @override
  final bool enabled;

  final calls = <String>[];
  final events = <(String, Map<String, Object>?)>[];

  @override
  Future<void> init() async => calls.add('init');

  @override
  Future<void> optIn() async => calls.add('optIn');

  @override
  Future<void> optOut() async => calls.add('optOut');

  @override
  Future<void> reset() async => calls.add('reset');

  @override
  Future<void> identify(
    String userId, {
    Map<String, Object>? properties,
  }) async => calls.add('identify');

  @override
  Future<void> capture(String event, {Map<String, Object>? properties}) async =>
      events.add((event, properties));
}

class MemoryPrefs implements IPrefsService {
  MemoryPrefs([Map<String, Object>? values]) : values = {...?values};

  final Map<String, Object> values;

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

class RecordingCrash implements CrashCollection {
  final collecting = <bool>[];
  var deletedUnsent = 0;
  final errors = <Object>[];

  @override
  Future<void> setCollectionEnabled(bool enabled) async =>
      collecting.add(enabled);

  @override
  Future<void> deleteUnsentReports() async => deletedUnsent++;

  @override
  Future<void> recordError(
    Object error,
    StackTrace? stack, {
    required bool fatal,
  }) async => errors.add(error);

  @override
  Future<void> recordFlutterError(FlutterErrorDetails details) async =>
      errors.add(details.exception);
}

ConsentGatedAnalyticsService gate({
  RecordingSdk? sdk,
  Map<String, Object>? saved,
}) => ConsentGatedAnalyticsService(sdk ?? RecordingSdk(), MemoryPrefs(saved));
