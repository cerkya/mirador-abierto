import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../medicinas/medicina_catalog.dart';

/// How many recent destinations the phone keeps.
const recientesMaximo = 5;

/// [ids] with [id] first, once, keeping at most [recientesMaximo].
List<String> conReciente(List<String> ids, String id) =>
    [id, ...ids.where((i) => i != id)].take(recientesMaximo).toList();

/// The last destinations of the planner, kept on the phone as stop ids only.
abstract interface class RecientesRutasStore {
  Future<List<String>> leer();
  Future<void> guardar(List<String> ids);
}

/// Keeps the recent destinations in memory, for a phone with no file store.
class MemoryRecientesRutasStore implements RecientesRutasStore {
  MemoryRecientesRutasStore([List<String> ids = const []]) : ids = [...ids];

  List<String> ids;

  @override
  Future<List<String>> leer() async => [...ids];

  @override
  Future<void> guardar(List<String> ids) async => this.ids = [...ids];
}

/// Keeps the recent destinations in `recientes.json` in [directory],
/// excluded from phone backups.
class FileRecientesRutasStore implements RecientesRutasStore {
  FileRecientesRutasStore({
    required this.directory,
    this.backup = const PlatformBackupExclusion(),
  });

  final Directory directory;
  final BackupExclusion backup;

  File get _file => File('${directory.path}/recientes.json');

  @override
  Future<List<String>> leer() async {
    if (!_file.existsSync()) return const [];
    try {
      final json = jsonDecode(await _file.readAsString());
      if (json is! List) return const [];
      return [
        for (final id in json)
          if (id is String && id.isNotEmpty) id,
      ].take(recientesMaximo).toList();
    } on FormatException catch (e) {
      debugPrint('[rutas] unreadable file: ${e.runtimeType}');
      return const [];
    }
  }

  @override
  Future<void> guardar(List<String> ids) async {
    await directory.create(recursive: true);
    await _file.writeAsString(jsonEncode(ids), flush: true);
    await backup.exclude(_file.path);
  }
}
