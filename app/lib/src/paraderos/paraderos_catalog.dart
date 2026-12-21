import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'paradero.dart';
import 'paraderos_api.dart';

/// What a refresh of the stops file came to.
sealed class ParaderosRefresh {
  const ParaderosRefresh();
}

/// A new file was downloaded and stored.
class ParaderosUpdated extends ParaderosRefresh {
  const ParaderosUpdated(this.index);

  final ParaderosIndex index;
}

/// The server said the stored file is current.
class ParaderosUnchanged extends ParaderosRefresh {
  const ParaderosUnchanged();
}

/// The file was already checked in the last 24 hours.
class ParaderosSkipped extends ParaderosRefresh {
  const ParaderosSkipped();
}

/// The phone has no connection to the server.
class ParaderosUnreachable extends ParaderosRefresh {
  const ParaderosUnreachable();
}

/// The server or its answer was bad.
class ParaderosFailed extends ParaderosRefresh {
  const ParaderosFailed();
}

/// The stops file on the phone.
abstract interface class ParaderosCatalog {
  /// The file kept on the phone, or null when there is none to read.
  Future<ParaderosIndex?> stored();

  /// Downloads the file when it was last checked more than a day ago.
  Future<ParaderosRefresh> refresh();
}

typedef ParaderosParser = Future<ParaderosIndex> Function(Uint8List bytes);

Future<ParaderosIndex> _parseInIsolate(Uint8List bytes) =>
    compute(parseParaderos, bytes);

/// The stops as a file in [directory], refreshed at most once a day.
class StoredParaderosCatalog implements ParaderosCatalog {
  StoredParaderosCatalog({
    required this.api,
    required this.directory,
    required this.preferences,
    DateTime Function()? now,
    ParaderosParser? parse,
  }) : _now = now ?? DateTime.now,
       _parse = parse ?? _parseInIsolate;

  static const _etagKey = 'mirador.paraderos.etag';
  static const _checkedKey = 'mirador.paraderos.revisado';
  static const _every = Duration(hours: 24);

  final ParaderosApi api;
  final Directory directory;
  final SharedPreferences preferences;
  final DateTime Function() _now;
  final ParaderosParser _parse;
  bool _usable = false;

  File get _file => File('${directory.path}/paraderos.json');

  @override
  Future<ParaderosIndex?> stored() async {
    _usable = false;
    try {
      if (!await _file.exists()) return null;
      final index = await _parse(await _file.readAsBytes());
      _usable = true;
      return index;
    } on Object {
      return null;
    }
  }

  @override
  Future<ParaderosRefresh> refresh() async {
    final checked = preferences.getInt(_checkedKey);
    final due =
        checked == null ||
        _now().difference(
              DateTime.fromMillisecondsSinceEpoch(checked, isUtc: true),
            ) >=
            _every;
    if (_usable && !due) return const ParaderosSkipped();
    try {
      final response = await api.fetch(
        etag: _usable ? preferences.getString(_etagKey) : null,
      );
      switch (response) {
        case ParaderosNotModified():
          await _markChecked();
          return const ParaderosUnchanged();
        case ParaderosDownloaded(:final bytes, :final etag):
          final index = await _parse(bytes);
          await _write(bytes);
          if (etag == null) {
            await preferences.remove(_etagKey);
          } else {
            await preferences.setString(_etagKey, etag);
          }
          await _markChecked();
          _usable = true;
          return ParaderosUpdated(index);
      }
    } on ParaderosOffline {
      return const ParaderosUnreachable();
    } on Object {
      return const ParaderosFailed();
    }
  }

  Future<void> _markChecked() =>
      preferences.setInt(_checkedKey, _now().toUtc().millisecondsSinceEpoch);

  Future<void> _write(Uint8List bytes) async {
    await directory.create(recursive: true);
    final temp = File('${_file.path}.tmp');
    await temp.writeAsBytes(bytes, flush: true);
    await temp.rename(_file.path);
  }
}
