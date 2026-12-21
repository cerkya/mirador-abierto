import 'package:equatable/equatable.dart';

import 'empresa_models.dart';
import 'veredicto_copy.dart';

enum RevisarStatus {
  form,
  loading,
  candidates,
  verdict,
  noResult,
  invalid,
  offline,
  failure,
}

const revisarTitle = '¿Es legal esta empresa?';
const revisarOfflineMessage =
    'Sin internet. Revisa tu conexión e intenta otra vez.';
const revisarFailureMessage = 'No pudimos revisar ahora. Intenta en un rato.';
const revisarLoadingMessage = 'Revisando… un momento.';
const revisarInvalidMessage =
    'Ese número no es un NIT de empresa. El NIT tiene 9 números y empieza '
    'por 8 o 9. No escribas tu cédula.';
const revisarCandidatesTitle = '¿Cuál es? Escoge una';

class RevisarState extends Equatable {
  const RevisarState({
    this.status = RevisarStatus.form,
    this.query = '',
    this.nombre = '',
    this.candidates = const [],
    this.verificacion,
  });

  final RevisarStatus status;
  final String query;
  final String nombre;
  final List<Empresa> candidates;
  final Verificacion? verificacion;

  String get invalidMessage => revisarInvalidMessage;

  String get noResultMessage =>
      'No encontramos “$query”. Revisa cómo se escribe o busca por NIT.';

  /// What Escuchar reads for the screen as it is now.
  String get spoken => switch (status) {
    RevisarStatus.form => revisarTitle,
    RevisarStatus.loading => revisarLoadingMessage,
    RevisarStatus.candidates => revisarCandidatesTitle,
    RevisarStatus.verdict =>
      verificacion?.veredicto.spoken ?? Veredicto.none.spoken,
    RevisarStatus.noResult => noResultMessage,
    RevisarStatus.invalid => revisarInvalidMessage,
    RevisarStatus.offline => revisarOfflineMessage,
    RevisarStatus.failure => revisarFailureMessage,
  };

  RevisarState copyWith({
    RevisarStatus? status,
    String? query,
    String? nombre,
    List<Empresa>? candidates,
    Verificacion? verificacion,
  }) => RevisarState(
    status: status ?? this.status,
    query: query ?? this.query,
    nombre: nombre ?? this.nombre,
    candidates: candidates ?? this.candidates,
    verificacion: verificacion ?? this.verificacion,
  );

  @override
  List<Object?> get props => [status, query, nombre, candidates, verificacion];
}
