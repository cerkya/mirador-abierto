import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../paraderos/device_location.dart';
import '../paraderos/geo.dart';
import 'hoy_copy.dart';
import 'stored_catalog.dart';
import 'wifi.dart';

enum WifiStatus {
  idle,
  loading,
  offline,
  failure,
  locating,
  results,
  none,
  location,
}

class WifiState extends Equatable {
  const WifiState({
    this.status = WifiStatus.idle,
    this.problema,
    this.results = const [],
  });

  final WifiStatus status;
  final UbicacionProblema? problema;
  final List<WifiCerca> results;

  /// What Escuchar reads for the card as it is now.
  String get spoken => switch (status) {
    WifiStatus.idle =>
      '$wifiTitle. $wifiAsk Toca Buscar WiFi gratis cerca de mí.',
    WifiStatus.loading => wifiLoadingMessage,
    WifiStatus.offline => wifiOfflineMessage,
    WifiStatus.failure => wifiFailureMessage,
    WifiStatus.locating => 'Buscando dónde estás…',
    WifiStatus.results => _spokenResults,
    WifiStatus.none => wifiNoneMessage,
    WifiStatus.location => ubicacionMensaje(
      problema ?? UbicacionProblema.sinSenal,
    ),
  };

  String get _spokenResults {
    final items = [
      for (var i = 0; i < results.length; i++)
        '${i + 1}. ${results[i].punto.nombre}, '
            '${results[i].punto.direccion == null ? '' : '${results[i].punto.direccion}, '}'
            '${distanceSpoken(results[i].metros)}.',
    ];
    return '$wifiTitle. El más cercano primero. ${items.join(' ')}';
  }

  @override
  List<Object?> get props => [status, problema, results];
}

class WifiCubit extends Cubit<WifiState> {
  WifiCubit(this._catalog, this._location) : super(const WifiState());

  final Catalog<WifiIndex> _catalog;
  final DeviceLocation _location;
  WifiIndex? _index;
  Future<void>? _loading;

  /// Opens the wifi file the first time the Hoy tab is shown. It never touches
  /// the location.
  Future<void> ensureLoaded() => _loading ??= _load().whenComplete(() {
    if (_index == null) _loading = null;
  });

  Future<void> retry() {
    _loading = null;
    return ensureLoaded();
  }

  Future<void> _load() async {
    _index = await _catalog.stored();
    if (isClosed) return;
    if (_index == null) emit(const WifiState(status: WifiStatus.loading));
    final refresh = await _catalog.refresh();
    if (isClosed) return;
    if (refresh.value != null) _index = refresh.value;
    if (_index == null) {
      emit(
        WifiState(
          status: refresh.status == CatalogRefresh.unreachable
              ? WifiStatus.offline
              : WifiStatus.failure,
        ),
      );
      return;
    }
    if (state.status == WifiStatus.loading) emit(const WifiState());
  }

  /// The person tapped "Buscar WiFi gratis cerca de mí": the one place
  /// location is asked.
  Future<void> useMyLocation() async {
    final index = _index;
    if (index == null || state.status == WifiStatus.locating) return;
    emit(const WifiState(status: WifiStatus.locating));
    final ubicacion = await ubicacionActual(_location);
    if (isClosed) return;
    final punto = ubicacion.punto;
    if (punto == null) {
      emit(
        WifiState(status: WifiStatus.location, problema: ubicacion.problema),
      );
      return;
    }
    final near = index.nearest(punto);
    emit(
      near.isEmpty
          ? const WifiState(status: WifiStatus.none)
          : WifiState(status: WifiStatus.results, results: near),
    );
  }

  Future<void> openSettings() => _location.openSettings();
}
