import 'package:equatable/equatable.dart';

import 'medicina_copy.dart';
import 'medicina_models.dart';

enum MedicinasStatus {
  idle,
  loading,
  offline,
  failure,
  form,
  reading,
  results,
  verdict,
  noResult,
}

const medicinasTitle = 'Revisar una medicina';
const medicinasLoadingMessage =
    'Bajando la lista del INVIMA… un momento. Solo la primera vez.';
const medicinasOfflineMessage =
    'Para revisar medicinas necesitamos bajar la lista del INVIMA una vez. '
    'Conéctate a internet e intenta otra vez.';
const medicinasFailureMessage =
    'No pudimos bajar la lista del INVIMA ahora. Intenta en un rato.';
const medicinasReadingMessage = 'Leyendo la caja… un momento.';
const medicinasScanNothingMessage =
    'No pudimos leer el registro en la foto. Busca donde dice INVIMA, '
    'toma la foto de cerca y con buena luz, o escríbelo.';
const medicinasScanFailedMessage =
    'No pudimos abrir la cámara. Escribe el nombre o el registro.';
const medicinasResultsTitle = '¿Cuál es? Escoge una';
const medicinasDisclaimer =
    'Esto es lo que dice el registro. Cómo tomarla te lo dice tu médico o tu farmacéutico.';

class MedicinasState extends Equatable {
  const MedicinasState({
    this.status = MedicinasStatus.idle,
    this.query = '',
    this.results = const [],
    this.total = 0,
    this.selected,
    this.generado,
    this.aviso,
  });

  final MedicinasStatus status;
  final String query;
  final List<Medicina> results;
  final int total;
  final Medicina? selected;
  final DateTime? generado;

  /// A message about the last scan, shown above the form.
  final String? aviso;

  String get noResultMessage => noEncontradoBody(query);

  /// What Escuchar reads for the screen as it is now.
  String get spoken => switch (status) {
    MedicinasStatus.idle || MedicinasStatus.form => aviso ?? medicinasTitle,
    MedicinasStatus.reading => medicinasReadingMessage,
    MedicinasStatus.loading => medicinasLoadingMessage,
    MedicinasStatus.offline => medicinasOfflineMessage,
    MedicinasStatus.failure => medicinasFailureMessage,
    MedicinasStatus.results => medicinasResultsTitle,
    MedicinasStatus.verdict => selected?.spoken ?? medicinasTitle,
    MedicinasStatus.noResult =>
      '${MedicinaVeredicto.noEncontrado.title}. $noResultMessage',
  };

  MedicinasState copyWith({
    MedicinasStatus? status,
    String? query,
    List<Medicina>? results,
    int? total,
    Medicina? selected,
    DateTime? generado,
  }) => MedicinasState(
    status: status ?? this.status,
    query: query ?? this.query,
    results: results ?? this.results,
    total: total ?? this.total,
    selected: selected ?? this.selected,
    generado: generado ?? this.generado,
  );

  @override
  List<Object?> get props => [
    status,
    query,
    results,
    total,
    selected,
    generado,
    aviso,
  ];
}
