import 'package:equatable/equatable.dart';

import 'obra.dart';
import 'obra_seguida.dart';
import 'obras_copy.dart';
import 'plata.dart';

enum ObrasStatus { inicio, buscando, resultados, vacio, offline, failure }

class ObrasState extends Equatable {
  const ObrasState({
    this.status = ObrasStatus.inicio,
    this.ciudad = '',
    this.resultados = const [],
    this.seguidas = const [],
    this.plata,
    this.plataFallo = false,
    this.aviso,
  });

  final ObrasStatus status;
  final String ciudad;
  final List<Obra> resultados;

  /// The followed works, those with news first.
  final List<ObraSeguida> seguidas;

  /// What the local entities of the last town searched contracted.
  final Plata? plata;

  /// The works came but the money of the town did not.
  final bool plataFallo;

  /// What happened with the last action, read aloud and shown once.
  final String? aviso;

  bool sigue(Obra obra) => seguidas.any((o) => o.id == obra.id);

  ObrasState copyWith({
    ObrasStatus? status,
    String? ciudad,
    List<Obra>? resultados,
    List<ObraSeguida>? seguidas,
    Plata? plata,
    bool sinPlata = false,
    bool? plataFallo,
    String? aviso,
  }) => ObrasState(
    status: status ?? this.status,
    ciudad: ciudad ?? this.ciudad,
    resultados: resultados ?? this.resultados,
    seguidas: seguidas ?? this.seguidas,
    plata: sinPlata ? null : plata ?? this.plata,
    plataFallo: plataFallo ?? this.plataFallo,
    aviso: aviso,
  );

  /// The followed works that changed since the person last looked.
  List<ObraSeguida> get conNovedades => [
    for (final s in seguidas)
      if (s.cambios.isNotEmpty) s,
  ];

  /// What Escuchar reads for the screen as it is now.
  String get spoken => [
    '$obrasTitle.',
    for (final s in conNovedades)
      'Novedades de ${s.actual.objeto}: ${s.cambios.join(' ')}',
    ?aviso,
    if (plata case final p?)
      plataSpoken(p)
    else if (plataFallo)
      plataFalloMessage,
    switch (status) {
      ObrasStatus.inicio => obrasPrompt,
      ObrasStatus.buscando => obrasBuscandoMessage,
      ObrasStatus.vacio => obrasVaciasMessage(ciudad),
      ObrasStatus.offline => obrasOfflineMessage,
      ObrasStatus.failure => obrasFailureMessage,
      ObrasStatus.resultados => [
        obrasEncontradasMessage(resultados.length),
        for (final o in resultados.take(3)) obraSpoken(o),
      ].join(' '),
    },
  ].join(' ');

  @override
  List<Object?> get props => [
    status,
    ciudad,
    resultados,
    seguidas,
    plata,
    plataFallo,
    aviso,
  ];
}
