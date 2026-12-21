import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../medicinas/medicina_catalog.dart';
import 'obra_seguida.dart';

/// Keeps the followed works on the phone, each with its current state and the
/// state the person last saw.
abstract interface class ObrasSeguidasStore {
  Future<List<ObraSeguida>> leer();
  Future<void> guardar(List<ObraSeguida> obras);
}

/// Keeps the followed works in a file excluded from phone backups.
class FileObrasSeguidasStore implements ObrasSeguidasStore {
  FileObrasSeguidasStore({
    required this.directory,
    this.backup = const PlatformBackupExclusion(),
  });

  final Directory directory;
  final BackupExclusion backup;

  File get _file => File('${directory.path}/seguidas.json');

  @override
  Future<List<ObraSeguida>> leer() async {
    if (!_file.existsSync()) return const [];
    try {
      final json = jsonDecode(await _file.readAsString());
      if (json is! List) return const [];
      return [for (final raw in json) ?ObraSeguida.tryFromJson(raw)];
    } on FormatException catch (e) {
      debugPrint('[obras] unreadable file: ${e.runtimeType}');
      return const [];
    }
  }

  @override
  Future<void> guardar(List<ObraSeguida> obras) async {
    await directory.create(recursive: true);
    await _file.writeAsString(
      jsonEncode([for (final o in obras) o.toJson()]),
      flush: true,
    );
    await backup.exclude(_file.path);
  }
}
