import 'dart:io';
import 'dart:typed_data';

import 'package:shared_preferences/shared_preferences.dart';

import 'hoy_http.dart';

/// What a refresh of a file kept on the phone came to.
enum CatalogRefresh { updated, unchanged, skipped, unreachable, failed }

/// A file kept on the phone, as the cubits need it.
abstract interface class Catalog<T> {
  /// The copy kept on the phone, or null when there is none to read.
  Future<T?> stored();

  /// Downloads the file when it was last checked more than a day ago.
  Future<({CatalogRefresh status, T? value})> refresh();
}

/// A file from the API kept on the phone, refreshed at most once a day with
/// If-None-Match, readable offline from the last copy.
class StoredCatalog<T> implements Catalog<T> {
  StoredCatalog({
    required this.name,
    required this.fetch,
    required this.directory,
    required this.preferences,
    required this.parse,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  static const _every = Duration(hours: 24);

  final String name;
  final Future<HoyFileResponse> Function({String? etag}) fetch;
  final Directory directory;
  final SharedPreferences preferences;
  final Future<T> Function(Uint8List bytes) parse;
  final DateTime Function() _now;
  bool _usable = false;

  String get _etagKey => 'mirador.$name.etag';
  String get _checkedKey => 'mirador.$name.revisado';
  File get _file => File('${directory.path}/$name.json');

  @override
  Future<T?> stored() async {
    _usable = false;
    try {
      if (!await _file.exists()) return null;
      final value = await parse(await _file.readAsBytes());
      _usable = true;
      return value;
    } on Object {
      return null;
    }
  }

  @override
  Future<({CatalogRefresh status, T? value})> refresh() async {
    final checked = preferences.getInt(_checkedKey);
    final due =
        checked == null ||
        _now().difference(
              DateTime.fromMillisecondsSinceEpoch(checked, isUtc: true),
            ) >=
            _every;
    if (_usable && !due) return (status: CatalogRefresh.skipped, value: null);
    try {
      final response = await fetch(
        etag: _usable ? preferences.getString(_etagKey) : null,
      );
      switch (response) {
        case HoyFileNotModified():
          await _markChecked();
          return (status: CatalogRefresh.unchanged, value: null);
        case HoyFileDownloaded(:final bytes, :final etag):
          final value = await parse(bytes);
          await _write(bytes);
          if (etag == null) {
            await preferences.remove(_etagKey);
          } else {
            await preferences.setString(_etagKey, etag);
          }
          await _markChecked();
          _usable = true;
          return (status: CatalogRefresh.updated, value: value);
      }
    } on HoyOffline {
      return (status: CatalogRefresh.unreachable, value: null);
    } on Object {
      return (status: CatalogRefresh.failed, value: null);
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
