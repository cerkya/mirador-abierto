import 'dart:convert';
import 'dart:io';

import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../medicinas/medicina_catalog.dart';
import 'queja_tema.dart';

const borradorKey = 'mirador.quejas.borrador';

/// The part of a letter worth keeping: never the name, cédula or address.
class Borrador extends Equatable {
  const Borrador({
    required this.tema,
    required this.hechos,
    required this.peticion,
    this.radicacion,
  });

  final QuejaTema tema;
  final String hechos;
  final String peticion;
  final DateTime? radicacion;

  static Borrador? tryFromJson(Object? raw) {
    if (raw is! Map) return null;
    final tema = QuejaTema.values.asNameMap()[raw['tema']];
    final hechos = raw['hechos'];
    final peticion = raw['peticion'];
    if (tema == null || hechos is! String || peticion is! String) return null;
    final fecha = raw['radicacion'];
    return Borrador(
      tema: tema,
      hechos: hechos,
      peticion: peticion,
      radicacion: fecha is String ? DateTime.tryParse(fecha) : null,
    );
  }

  Map<String, Object> toJson() => {
    'tema': tema.name,
    'hechos': hechos,
    'peticion': peticion,
    if (radicacion != null)
      'radicacion':
          '${radicacion!.year.toString().padLeft(4, '0')}-'
          '${radicacion!.month.toString().padLeft(2, '0')}-'
          '${radicacion!.day.toString().padLeft(2, '0')}',
  };

  @override
  List<Object?> get props => [tema, hechos, peticion, radicacion];
}

abstract interface class QuejasBorradores {
  Future<Borrador?> leer();
  Future<void> guardar(Borrador borrador);
  Future<void> borrar();
}

/// Keeps the draft in a file excluded from phone backups. A draft an earlier
/// version left in shared preferences moves to the file the first time it is
/// read.
class FileQuejasBorradores implements QuejasBorradores {
  FileQuejasBorradores({
    required this.directory,
    required this.preferences,
    this.backup = const PlatformBackupExclusion(),
  });

  final Directory directory;
  final SharedPreferences preferences;
  final BackupExclusion backup;

  File get _file => File('${directory.path}/borrador.json');

  @override
  Future<Borrador?> leer() async {
    await _migrar();
    if (!_file.existsSync()) return null;
    try {
      return Borrador.tryFromJson(jsonDecode(await _file.readAsString()));
    } on FormatException catch (e) {
      debugPrint('[quejas] unreadable draft: ${e.runtimeType}');
      return null;
    }
  }

  Future<void> _migrar() async {
    final old = preferences.getString(borradorKey);
    if (old == null) return;
    try {
      if (!_file.existsSync()) {
        final borrador = Borrador.tryFromJson(jsonDecode(old));
        if (borrador != null) await guardar(borrador);
      }
    } on FormatException {
      debugPrint('[quejas] unreadable old draft: FormatException');
    } on FileSystemException {
      return;
    }
    await preferences.remove(borradorKey);
  }

  @override
  Future<void> guardar(Borrador borrador) async {
    await directory.create(recursive: true);
    final tmp = File('${_file.path}.tmp');
    await tmp.writeAsString(jsonEncode(borrador.toJson()), flush: true);
    await tmp.rename(_file.path);
    await backup.exclude(_file.path);
  }

  @override
  Future<void> borrar() async {
    if (_file.existsSync()) await _file.delete();
  }
}
