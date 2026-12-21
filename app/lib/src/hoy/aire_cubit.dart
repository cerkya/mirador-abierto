import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../paraderos/device_location.dart';
import '../paraderos/geo.dart';
import 'aire.dart';
import 'hoy_apis.dart';
import 'hoy_copy.dart';
import 'hoy_http.dart';

enum AireStatus {
  idle,
  locating,
  loading,
  result,
  noStation,
  unavailable,
  location,
}

class AireState extends Equatable {
  const AireState({this.status = AireStatus.idle, this.problema, this.cerca});

  final AireStatus status;
  final UbicacionProblema? problema;
  final AireCerca? cerca;

  /// What Escuchar reads for the card as it is now.
  String get spoken => switch (status) {
    AireStatus.idle => '$aireTitle. $aireAsk Toca Ver el aire cerca de ti.',
    AireStatus.locating => 'Buscando dónde estás…',
    AireStatus.loading => aireLoadingMessage,
    AireStatus.result => _spokenResult,
    AireStatus.noStation => aireNoStationMessage,
    AireStatus.unavailable => aireUnavailableMessage,
    AireStatus.location => ubicacionMensaje(
      problema ?? UbicacionProblema.sinSenal,
    ),
  };

  String get _spokenResult {
    final c = cerca;
    if (c == null) return aireUnavailableMessage;
    final e = c.estacion;
    return '$aireTitle. Estación ${e.nombre}, a ${distanceSpoken(c.metros)}. '
        'El aire está: ${e.categoria.label}. ${e.categoria.consejo} '
        '${medidoA(e.hora)}';
  }

  @override
  List<Object?> get props => [status, problema, cerca];
}

class AireCubit extends Cubit<AireState> {
  AireCubit(this._api, this._location) : super(const AireState());

  final AireApi _api;
  final DeviceLocation _location;
  bool _busy = false;

  /// The person tapped "Ver el aire cerca de ti": the one place location is
  /// asked. The whole station list is downloaded and the nearest is picked
  /// here, so nothing about the person is sent.
  Future<void> check() async {
    if (_busy) return;
    _busy = true;
    try {
      emit(const AireState(status: AireStatus.locating));
      final ubicacion = await ubicacionActual(_location);
      if (isClosed) return;
      final punto = ubicacion.punto;
      if (punto == null) {
        emit(
          AireState(status: AireStatus.location, problema: ubicacion.problema),
        );
        return;
      }
      emit(const AireState(status: AireStatus.loading));
      try {
        final estaciones = await _api.estaciones();
        if (isClosed) return;
        final cerca = estacionMasCercana(estaciones, punto);
        emit(
          cerca == null
              ? const AireState(status: AireStatus.noStation)
              : AireState(status: AireStatus.result, cerca: cerca),
        );
      } on HoyException {
        if (isClosed) return;
        emit(const AireState(status: AireStatus.unavailable));
      }
    } finally {
      _busy = false;
    }
  }

  Future<void> openSettings() => _location.openSettings();
}
