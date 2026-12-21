import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'dinero.dart';
import 'hoy_copy.dart';
import 'pico_y_placa.dart';
import 'stored_catalog.dart';

enum DineroStatus { loading, offline, failure, ready }

class DineroState extends Equatable {
  const DineroState({
    this.status = DineroStatus.loading,
    this.dinero,
    this.desactualizado = false,
  });

  final DineroStatus status;
  final Dinero? dinero;

  /// Whether [dinero] is a saved copy the phone could not refresh.
  final bool desactualizado;

  /// Whether the TRM shown applies to the day of [ahora] in Colombia.
  bool trmDeHoy(DateTime ahora) {
    final trm = dinero?.trm;
    if (trm == null) return false;
    final hoy = fechaEnBogota(ahora);
    return !hoy.isBefore(trm.fecha) && !hoy.isAfter(trm.vigenteHasta);
  }

  /// What Escuchar reads for the card at [ahora].
  String spoken(DateTime ahora) => switch (status) {
    DineroStatus.loading => '$dineroTitle. $dineroLoadingMessage',
    DineroStatus.offline => '$dineroTitle. $dineroOfflineMessage',
    DineroStatus.failure => '$dineroTitle. $dineroFailureMessage',
    DineroStatus.ready => _spokenReady(ahora),
  };

  String _spokenReady(DateTime ahora) {
    final trm = dinero?.trm;
    final tasas = dinero?.tasas;
    final consumo = tasas?.consumo;
    final fuente = dinero == null ? null : dineroFuente(dinero!);
    return [
      '$dineroTitle.',
      if (trm == null)
        'Dólar, TRM: ${dineroNoDisponible.toLowerCase()}.'
      else if (trmDeHoy(ahora))
        'Dólar hoy, TRM: ${pesosHablados(trm.valor)}.'
      else
        'Dólar, ${dineroTrmFecha(trm.fecha, deHoy: false)}: '
            '${pesosHablados(trm.valor)}.',
      if (tasas == null || consumo == null)
        '$dineroUsura: ${dineroNoDisponible.toLowerCase()}.'
      else
        '$dineroUsura para consumo y ordinario: '
            '${porcentajeHablado(consumo.usura)}, del '
            '${fechaLarga(tasas.vigenciaDesde)} al '
            '${fechaLarga(tasas.vigenciaHasta)}.',
      if (fuente != null) '$fuente.',
      if (desactualizado && dinero != null) dineroGuardado(dinero!.revisado),
    ].join(' ');
  }

  @override
  List<Object?> get props => [status, dinero, desactualizado];
}

class DineroCubit extends Cubit<DineroState> {
  DineroCubit(this._catalog) : super(const DineroState());

  final Catalog<Dinero> _catalog;
  Dinero? _dinero;
  bool _abierto = false;
  Future<void>? _loading;

  /// Shows the saved copy at once, then asks for a fresh one; the catalog
  /// downloads at most once a day.
  Future<void> ensureLoaded() =>
      _loading ??= _load().whenComplete(() => _loading = null);

  Future<void> retry() => ensureLoaded();

  Future<void> _load() async {
    if (!_abierto) {
      _abierto = true;
      _dinero = await _catalog.stored();
      if (isClosed) return;
    }
    final guardado = _dinero;
    emit(guardado == null ? const DineroState() : _listo(guardado));
    final refresh = await _catalog.refresh();
    if (isClosed) return;
    if (refresh.value != null) _dinero = refresh.value;
    final dinero = _dinero;
    if (dinero == null) {
      emit(
        DineroState(
          status: refresh.status == CatalogRefresh.unreachable
              ? DineroStatus.offline
              : DineroStatus.failure,
        ),
      );
      return;
    }
    emit(
      _listo(
        dinero,
        desactualizado:
            refresh.status == CatalogRefresh.unreachable ||
            refresh.status == CatalogRefresh.failed,
      ),
    );
  }

  DineroState _listo(Dinero dinero, {bool desactualizado = false}) =>
      DineroState(
        status: DineroStatus.ready,
        dinero: dinero,
        desactualizado: desactualizado,
      );
}
