import 'dart:convert';
import 'dart:io';

import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';

import 'medicina_catalog.dart';

/// A time of day for a reminder, in Bogotá time.
class HoraDelDia extends Equatable implements Comparable<HoraDelDia> {
  const HoraDelDia(this.hora, this.minuto);

  final int hora;
  final int minuto;

  /// The times offered when setting a reminder.
  static const opciones = [
    HoraDelDia(6, 0),
    HoraDelDia(8, 0),
    HoraDelDia(12, 0),
    HoraDelDia(14, 0),
    HoraDelDia(18, 0),
    HoraDelDia(20, 0),
    HoraDelDia(22, 0),
  ];

  /// How the time reads in Colombia, such as `8:00 a. m.` or `12:00 m.`.
  String get etiqueta {
    final h = hora % 12 == 0 ? 12 : hora % 12;
    final m = minuto.toString().padLeft(2, '0');
    if (hora == 12 && minuto == 0) return '12:00 m.';
    return '$h:$m ${hora < 12 ? 'a. m.' : 'p. m.'}';
  }

  @override
  int compareTo(HoraDelDia other) =>
      (hora * 60 + minuto).compareTo(other.hora * 60 + other.minuto);

  @override
  List<Object?> get props => [hora, minuto];
}

/// Joins times as Spanish prose: `8:00 a. m. y 8:00 p. m.`.
String unirHoras(List<HoraDelDia> horas) {
  final etiquetas = [for (final h in horas) h.etiqueta];
  if (etiquetas.length < 2) return etiquetas.join();
  return '${etiquetas.sublist(0, etiquetas.length - 1).join(', ')} '
      'y ${etiquetas.last}';
}

/// A daily reminder to take one medicine. It lives only on the phone.
class Recordatorio extends Equatable {
  const Recordatorio({
    required this.id,
    required this.medicina,
    required this.horas,
  });

  static const maxHoras = 7;

  final int id;
  final String medicina;
  final List<HoraDelDia> horas;

  /// The notification id of each time, unique across reminders.
  List<int> get avisos => [for (var i = 0; i < horas.length; i++) id * 10 + i];

  static Recordatorio? tryFromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id'];
    final medicina = raw['medicina'];
    final horas = raw['horas'];
    if (id is! int || medicina is! String || horas is! List) return null;
    final parsed = <HoraDelDia>[
      for (final h in horas)
        if (h is List && h.length == 2 && h[0] is int && h[1] is int)
          HoraDelDia(h[0] as int, h[1] as int),
    ];
    if (parsed.isEmpty) return null;
    return Recordatorio(id: id, medicina: medicina, horas: parsed);
  }

  Map<String, Object> toJson() => {
    'id': id,
    'medicina': medicina,
    'horas': [
      for (final h in horas) [h.hora, h.minuto],
    ],
  };

  @override
  List<Object?> get props => [id, medicina, horas];
}

/// Keeps the reminders on the phone.
abstract interface class RecordatoriosStore {
  Future<List<Recordatorio>> leer();
  Future<void> guardar(List<Recordatorio> recordatorios);
}

/// Keeps the reminders in a file excluded from phone backups, like the
/// medicine catalog.
class FileRecordatoriosStore implements RecordatoriosStore {
  FileRecordatoriosStore({
    required this.directory,
    this.backup = const PlatformBackupExclusion(),
  });

  final Directory directory;
  final BackupExclusion backup;

  File get _file => File('${directory.path}/recordatorios.json');

  @override
  Future<List<Recordatorio>> leer() async {
    if (!_file.existsSync()) return const [];
    try {
      final json = jsonDecode(await _file.readAsString());
      if (json is! List) return const [];
      return [for (final raw in json) ?Recordatorio.tryFromJson(raw)];
    } on FormatException catch (e) {
      debugPrint('[recordatorios] unreadable file: ${e.runtimeType}');
      return const [];
    }
  }

  @override
  Future<void> guardar(List<Recordatorio> recordatorios) async {
    await directory.create(recursive: true);
    await _file.writeAsString(
      jsonEncode([for (final r in recordatorios) r.toJson()]),
      flush: true,
    );
    await backup.exclude(_file.path);
  }
}

/// A notification that rings once, at [cuando] in local wall-clock time.
class AvisoUnico extends Equatable {
  const AvisoUnico({
    required this.id,
    required this.cuando,
    required this.titulo,
    required this.cuerpo,
  });

  final int id;
  final DateTime cuando;
  final String titulo;
  final String cuerpo;

  @override
  List<Object?> get props => [id, cuando, titulo, cuerpo];
}

/// Shows reminders as phone notifications: daily ones for medicines and
/// one-off ones for deadlines.
abstract interface class Avisador {
  /// Asks for permission to notify, the first time it is needed.
  Future<bool> pedirPermiso();

  /// Whether reminders ring at the exact minute. Android 14 and later only
  /// allow it after the person turns on "Alarmas y recordatorios".
  Future<bool> horaExacta();

  /// Opens the phone setting that allows exact reminders.
  Future<bool> pedirHoraExacta();

  Future<void> programar(Recordatorio recordatorio);

  Future<void> cancelar(Recordatorio recordatorio);

  /// Schedules [aviso]; one with the same id is replaced.
  Future<void> programarUnico(AvisoUnico aviso);

  Future<void> cancelarUnico(int id);
}
