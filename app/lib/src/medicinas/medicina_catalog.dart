import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'medicina_catalog_api.dart';
import 'medicina_models.dart';

/// What a refresh of the catalog came to.
sealed class CatalogRefresh {
  const CatalogRefresh();
}

/// A new catalog was downloaded and stored.
class CatalogUpdated extends CatalogRefresh {
  const CatalogUpdated(this.index);

  final MedicinaIndex index;
}

/// The server said the stored catalog is current.
class CatalogUnchanged extends CatalogRefresh {
  const CatalogUnchanged();
}

/// The catalog was already checked in the last 24 hours.
class CatalogSkipped extends CatalogRefresh {
  const CatalogSkipped();
}

/// The phone has no connection to the server.
class CatalogUnreachable extends CatalogRefresh {
  const CatalogUnreachable();
}

/// The server or its answer was bad.
class CatalogFailed extends CatalogRefresh {
  const CatalogFailed();
}

/// The INVIMA catalog on the phone.
abstract interface class MedicinaCatalog {
  /// The catalog kept on the phone, or null when there is none to read.
  Future<MedicinaIndex?> stored();

  /// Downloads the catalog when it was last checked more than a day ago.
  Future<CatalogRefresh> refresh();
}

/// Keeps a file out of the phone's backups.
abstract interface class BackupExclusion {
  Future<void> exclude(String path);
}

/// The iOS channel that sets `isExcludedFromBackup` on a file.
const platformBackupChannel = 'com.cerkya.mirador/backup';

/// On iOS asks the app to set `isExcludedFromBackup`. Android keeps the file
/// out of backups with the rules in `res/xml`, so there is nothing to do here.
class PlatformBackupExclusion implements BackupExclusion {
  const PlatformBackupExclusion();

  static const _channel = MethodChannel(platformBackupChannel);

  @override
  Future<void> exclude(String path) async {
    if (defaultTargetPlatform != TargetPlatform.iOS) return;
    await _channel.invokeMethod<void>('exclude', path);
  }
}

typedef CatalogParser = Future<MedicinaIndex> Function(Uint8List bytes);

Future<MedicinaIndex> _parseInIsolate(Uint8List bytes) =>
    compute(parseCatalog, bytes);

/// The catalog as a file in [directory], refreshed at most once a day.
class StoredMedicinaCatalog implements MedicinaCatalog {
  StoredMedicinaCatalog({
    required this.api,
    required this.directory,
    required this.preferences,
    this.backupExclusion = const PlatformBackupExclusion(),
    DateTime Function()? now,
    CatalogParser? parse,
  }) : _now = now ?? DateTime.now,
       _parse = parse ?? _parseInIsolate;

  static const _etagKey = 'mirador.medicinas.etag';
  static const _checkedKey = 'mirador.medicinas.revisado';
  static const _every = Duration(hours: 24);

  final MedicinaCatalogApi api;
  final Directory directory;
  final SharedPreferences preferences;
  final BackupExclusion backupExclusion;
  final DateTime Function() _now;
  final CatalogParser _parse;
  bool _usable = false;

  File get _file => File('${directory.path}/catalogo.json');

  @override
  Future<MedicinaIndex?> stored() async {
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
  Future<CatalogRefresh> refresh() async {
    final checked = preferences.getInt(_checkedKey);
    final due =
        checked == null ||
        _now().difference(
              DateTime.fromMillisecondsSinceEpoch(checked, isUtc: true),
            ) >=
            _every;
    if (_usable && !due) return const CatalogSkipped();
    try {
      final response = await api.fetch(
        etag: _usable ? preferences.getString(_etagKey) : null,
      );
      switch (response) {
        case CatalogNotModified():
          await _markChecked();
          return const CatalogUnchanged();
        case CatalogDownloaded(:final bytes, :final etag):
          final index = await _parse(bytes);
          await _write(bytes);
          if (etag == null) {
            await preferences.remove(_etagKey);
          } else {
            await preferences.setString(_etagKey, etag);
          }
          await _markChecked();
          _usable = true;
          return CatalogUpdated(index);
      }
    } on CatalogOffline {
      return const CatalogUnreachable();
    } on Object {
      return const CatalogFailed();
    }
  }

  Future<void> _markChecked() =>
      preferences.setInt(_checkedKey, _now().toUtc().millisecondsSinceEpoch);

  Future<void> _write(Uint8List bytes) async {
    await directory.create(recursive: true);
    final temp = File('${_file.path}.tmp');
    await temp.writeAsBytes(bytes, flush: true);
    await temp.rename(_file.path);
    await backupExclusion.exclude(_file.path);
  }
}
