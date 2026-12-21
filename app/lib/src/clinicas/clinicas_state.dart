import 'package:equatable/equatable.dart';

import 'clinica.dart';
import 'clinicas_copy.dart';

enum ClinicasStatus {
  inicio,
  buscando,
  encontrada,
  noEncontrada,
  offline,
  failure,
}

class ClinicasState extends Equatable {
  const ClinicasState({
    this.status = ClinicasStatus.inicio,
    this.consulta = '',
    this.busqueda,
    this.aviso,
  });

  final ClinicasStatus status;

  /// The name or NIT of the last search.
  final String consulta;

  /// What the REPS answered for the last search.
  final BusquedaClinicas? busqueda;

  /// What happened with the last action, read aloud and shown once.
  final String? aviso;

  List<Clinica> get resultados => busqueda?.resultados ?? const [];

  ClinicasState copyWith({
    ClinicasStatus? status,
    String? consulta,
    BusquedaClinicas? busqueda,
    String? aviso,
  }) => ClinicasState(
    status: status ?? this.status,
    consulta: consulta ?? this.consulta,
    busqueda: busqueda ?? this.busqueda,
    aviso: aviso,
  );

  /// What Escuchar reads for the screen as it is now.
  String get spoken => [
    clinicasTitle,
    ?aviso,
    switch (status) {
      ClinicasStatus.inicio => clinicasPrompt,
      ClinicasStatus.buscando => clinicasBuscandoMessage,
      ClinicasStatus.offline => clinicasOfflineMessage,
      ClinicasStatus.failure => clinicasFailureMessage,
      ClinicasStatus.noEncontrada => [
        '$clinicaNoEncontradaTitle.',
        clinicaNoEncontradaMessage(consulta, busqueda?.fechaCorte),
      ].join(' '),
      ClinicasStatus.encontrada => [
        '$clinicaHabilitadaTitle.',
        clinicasEncontradasMessage(resultados.length),
        ?clinicasCorteMessage(busqueda?.fechaCorte),
        clinicaConfirmaMessage,
        for (final c in resultados.take(3)) clinicaSpoken(c),
      ].join(' '),
    },
  ].join(' ');

  @override
  List<Object?> get props => [status, consulta, busqueda, aviso];
}
