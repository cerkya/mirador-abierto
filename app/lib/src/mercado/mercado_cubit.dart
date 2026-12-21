import 'package:flutter_bloc/flutter_bloc.dart';

import 'mercado_api.dart';
import 'mercado_state.dart';
import 'precio_models.dart';
import 'precios_widget.dart';

class MercadoCubit extends Cubit<MercadoState> {
  MercadoCubit(this._api, this._now, {this._widget = const SinPreciosWidget()})
    : super(const MercadoState());

  final MercadoApi _api;
  final DateTime Function() _now;
  final PreciosWidget _widget;

  Future<void> loadOnce() async {
    if (state.status != MercadoStatus.initial) return;
    await load();
  }

  Future<void> load() async {
    emit(MercadoState(status: MercadoStatus.loading, query: state.query));
    try {
      final boletin = await _api.boletin();
      if (isClosed) return;
      emit(
        MercadoState(
          status: boletin == null ? MercadoStatus.empty : MercadoStatus.ready,
          boletin: boletin,
          query: state.query,
          ahora: _now(),
        ),
      );
      if (boletin != null) await _alWidget(boletin);
    } on MercadoException catch (e) {
      if (isClosed) return;
      final guardado = e.guardado;
      emit(
        guardado != null
            ? MercadoState(
                status: MercadoStatus.ready,
                boletin: guardado,
                query: state.query,
                ahora: _now(),
                guardado: true,
              )
            : MercadoState(
                status: e is MercadoOffline
                    ? MercadoStatus.offline
                    : MercadoStatus.failure,
                query: state.query,
              ),
      );
      if (guardado != null) await _alWidget(guardado);
    }
  }

  Future<void> _alWidget(Boletin boletin) async {
    try {
      await _widget.mostrar(boletin);
    } on Object {
      return;
    }
  }

  void seleccionar(String producto) => emit(
    MercadoState(
      status: state.status,
      boletin: state.boletin,
      query: state.query,
      ahora: state.ahora,
      guardado: state.guardado,
      seleccionado: producto,
    ),
  );

  void elegirSemana(int semana) {
    final lectura = state.lectura;
    if (lectura == null || !lectura.hayLinea) return;
    final i = semana.clamp(0, lectura.valores.length - 1);
    if (i == lectura.indice) return;
    emit(state.copyWith(semana: i));
  }

  void search(String query) => emit(state.copyWith(query: query.trim()));
}
