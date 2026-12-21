import 'dart:convert';
import 'dart:io';

import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';

import '../medicinas/medicina_catalog.dart';
import 'dias_habiles.dart';
import 'peticion.dart';
import 'queja_tema.dart';

/// A petition the person already filed, kept to follow its deadline. It holds
/// no name, cédula, address or letter text.
class QuejaEnviada extends Equatable {
  const QuejaEnviada({
    required this.id,
    required this.tema,
    required this.radicacion,
    this.entidad,
    this.radicado,
    this.respondida,
  });

  final int id;
  final QuejaTema tema;
  final DateTime radicacion;

  /// The company or office it went to, such as `Sanitas`.
  final String? entidad;

  /// The filing number the entity gave back.
  final String? radicado;

  /// The day the entity answered, once the person marked it so.
  final DateTime? respondida;

  QuejaEnviada conRespuesta(DateTime dia) => QuejaEnviada(
    id: id,
    tema: tema,
    radicacion: radicacion,
    entidad: entidad,
    radicado: radicado,
    respondida: DateTime(dia.year, dia.month, dia.day),
  );

  DateTime get plazo => sumarDiasHabiles(radicacion, diasParaResponder);

  /// Who it went to, in words.
  String get destino => entidad ?? tema.primero;

  static QuejaEnviada? tryFromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id'];
    final tema = QuejaTema.values.asNameMap()[raw['tema']];
    final radicacion = switch (raw['radicacion']) {
      final String v => DateTime.tryParse(v),
      _ => null,
    };
    if (id is! int || tema == null || radicacion == null) return null;
    final respondida = switch (raw['respondida']) {
      final String v => DateTime.tryParse(v),
      _ => null,
    };
    String? texto(String key) => switch (raw[key]) {
      final String v when v.trim().isNotEmpty => v.trim(),
      _ => null,
    };
    return QuejaEnviada(
      id: id,
      tema: tema,
      radicacion: DateTime(radicacion.year, radicacion.month, radicacion.day),
      entidad: texto('entidad'),
      radicado: texto('radicado'),
      respondida: respondida == null
          ? null
          : DateTime(respondida.year, respondida.month, respondida.day),
    );
  }

  static String _fecha(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  Map<String, Object> toJson() => {
    'id': id,
    'tema': tema.name,
    'radicacion': _fecha(radicacion),
    'entidad': ?entidad,
    'radicado': ?radicado,
    if (respondida case final d?) 'respondida': _fecha(d),
  };

  @override
  List<Object?> get props => [
    id,
    tema,
    radicacion,
    entidad,
    radicado,
    respondida,
  ];
}

/// Keeps the filed petitions on the phone.
abstract interface class MisQuejasStore {
  Future<List<QuejaEnviada>> leer();
  Future<void> guardar(List<QuejaEnviada> quejas);
}

/// Keeps the filed petitions in a file excluded from phone backups.
class FileMisQuejasStore implements MisQuejasStore {
  FileMisQuejasStore({
    required this.directory,
    this.backup = const PlatformBackupExclusion(),
  });

  final Directory directory;
  final BackupExclusion backup;

  File get _file => File('${directory.path}/enviadas.json');

  @override
  Future<List<QuejaEnviada>> leer() async {
    if (!_file.existsSync()) return const [];
    try {
      final json = jsonDecode(await _file.readAsString());
      if (json is! List) return const [];
      return [for (final raw in json) ?QuejaEnviada.tryFromJson(raw)];
    } on FormatException catch (e) {
      debugPrint('[mis_quejas] unreadable file: ${e.runtimeType}');
      return const [];
    }
  }

  @override
  Future<void> guardar(List<QuejaEnviada> quejas) async {
    await directory.create(recursive: true);
    await _file.writeAsString(
      jsonEncode([for (final q in quejas) q.toJson()]),
      flush: true,
    );
    await backup.exclude(_file.path);
  }
}
