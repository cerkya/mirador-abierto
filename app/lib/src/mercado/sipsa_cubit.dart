import 'package:flutter_bloc/flutter_bloc.dart';

import '../settings/municipio.dart';
import 'mercado_api.dart';
import 'sipsa_api.dart';
import 'sipsa_models.dart';
import 'sipsa_state.dart';

/// Loads the SIPSA prices of the chosen town's market, or of the nearest
/// market town when the chosen one has none.
class SipsaCubit extends Cubit<SipsaState> {
  SipsaCubit(this._api, this._municipios) : super(const SipsaState());

  final SipsaApi _api;
  final MunicipiosCatalog _municipios;

  /// Shows [municipio]; loads only when it is not the town already shown.
  Future<void> elegir(Municipio municipio) async {
    if (state.status != SipsaStatus.initial &&
        state.municipio?.codigo == municipio.codigo) {
      return;
    }
    await _cargar(municipio);
  }

  /// Loads the chosen town again.
  Future<void> load() async {
    final municipio = state.municipio;
    if (municipio != null) await _cargar(municipio);
  }

  void search(String query) => emit(state.copyWith(query: query.trim()));

  bool _sigue(Municipio municipio) =>
      !isClosed && state.municipio?.codigo == municipio.codigo;

  Future<void> _cargar(Municipio municipio) async {
    emit(
      SipsaState(
        status: SipsaStatus.loading,
        municipio: municipio,
        query: state.query,
      ),
    );
    final municipios = await _municipios.cargar();
    if (!_sigue(municipio)) return;

    List<MercadoSipsa> mercados;
    try {
      mercados = await _api.mercados();
    } on MercadoException catch (e) {
      if (!_sigue(municipio)) return;
      final guardados = _api.mercadosGuardados();
      if (guardados == null) return _fallo(municipio, e);
      mercados = guardados;
    }
    if (!_sigue(municipio)) return;

    final codigos = {for (final m in mercados) m.municipioId};
    final mercado = codigos.contains(municipio.codigo)
        ? municipio
        : municipios.cercanoEntre(municipio.codigo, codigos);
    if (mercado == null) return _vacio(municipio, null);

    PreciosSipsa? precios;
    var guardado = false;
    try {
      precios = await _api.precios(mercado.codigo);
    } on MercadoException catch (e) {
      if (!_sigue(municipio)) return;
      precios = _api.preciosGuardados(mercado.codigo);
      if (precios == null) return _fallo(municipio, e);
      guardado = true;
    }
    if (!_sigue(municipio)) return;

    final conItems = precios?.mercados.any((p) => p.items.isNotEmpty) ?? false;
    if (!conItems) return _vacio(municipio, mercado);
    emit(
      SipsaState(
        status: SipsaStatus.ready,
        municipio: municipio,
        mercado: mercado,
        precios: precios,
        guardado: guardado,
        query: state.query,
      ),
    );
  }

  void _vacio(Municipio municipio, Municipio? mercado) => emit(
    SipsaState(
      status: SipsaStatus.empty,
      municipio: municipio,
      mercado: mercado,
      query: state.query,
    ),
  );

  void _fallo(Municipio municipio, MercadoException e) => emit(
    SipsaState(
      status: e is MercadoOffline ? SipsaStatus.offline : SipsaStatus.failure,
      municipio: municipio,
      query: state.query,
    ),
  );
}
