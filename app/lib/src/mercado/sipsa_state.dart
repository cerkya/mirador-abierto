import 'package:equatable/equatable.dart';

import '../settings/municipio.dart';
import 'mercado_copy.dart';
import 'sipsa_copy.dart';
import 'sipsa_models.dart';

enum SipsaStatus { initial, loading, ready, empty, offline, failure }

const _leidosMaximo = 3;

/// The SIPSA prices Mercado shows for a town other than Bogotá.
class SipsaState extends Equatable {
  const SipsaState({
    this.status = SipsaStatus.initial,
    this.municipio,
    this.mercado,
    this.precios,
    this.guardado = false,
    this.query = '',
  });

  final SipsaStatus status;

  /// The town the person chose.
  final Municipio? municipio;

  /// The town whose market is shown: [municipio] or the nearest market town.
  final Municipio? mercado;
  final PreciosSipsa? precios;

  /// True when [precios] are the last ones saved on this phone.
  final bool guardado;
  final String query;

  /// True when the market shown is in another town than the chosen one.
  bool get cercano =>
      municipio != null && mercado != null && mercado != municipio;

  String? get cercanoTexto =>
      cercano ? sipsaCercano(municipio!.consulta, mercado!.consulta) : null;

  String? get titulo => switch (mercado ?? municipio) {
    final m? => sipsaTitulo(m.consulta),
    null => null,
  };

  /// Each market with only the products that match [query].
  List<PlazaSipsa> get plazas {
    final mercados = precios?.mercados ?? const <PlazaSipsa>[];
    final buscado = plegado(query);
    if (buscado.isEmpty) return mercados;
    return [
      for (final plaza in mercados)
        plaza.con([
          for (final p in plaza.items)
            if (plegado(p.articulo).contains(buscado)) p,
        ]),
    ];
  }

  /// The message shown instead of prices while there are none.
  String get mensaje => switch (status) {
    SipsaStatus.empty => sipsaVacio(mercado?.consulta),
    SipsaStatus.offline => mercadoOfflineMessage,
    SipsaStatus.failure => mercadoFailureMessage,
    _ => mercadoLoadingMessage,
  };

  /// What Escuchar reads for the screen as it is now.
  String get spoken => switch (status) {
    SipsaStatus.ready => _leido(),
    SipsaStatus.empty => [?cercanoTexto, mensaje].join(' '),
    _ => mensaje,
  };

  String _leido() {
    final plazas = this.plazas;
    final encontrados = [for (final p in plazas) ...p.items];
    return [
      if (titulo case final t?) '$t.',
      if (guardado) mercadoGuardadoMessage,
      ?cercanoTexto,
      for (final p in plazas) sipsaFuente(p),
      if (query.isEmpty)
        sipsaPrompt
      else if (encontrados.isEmpty)
        sipsaSinCoincidencia(query)
      else
        ...encontrados.take(_leidosMaximo).map(sipsaHablado),
    ].join(' ');
  }

  SipsaState copyWith({String? query}) => SipsaState(
    status: status,
    municipio: municipio,
    mercado: mercado,
    precios: precios,
    guardado: guardado,
    query: query ?? this.query,
  );

  @override
  List<Object?> get props => [
    status,
    municipio,
    mercado,
    precios,
    guardado,
    query,
  ];
}
