import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../hoy/hoy_copy.dart';
import '../paraderos/device_location.dart';
import 'municipio.dart';
import 'settings.dart';

class MunicipioCercanoState extends Equatable {
  const MunicipioCercanoState({this.cercano});

  /// The town whose seat is nearest to the phone, when it could say.
  final Municipio? cercano;

  @override
  List<Object?> get props => [cercano];
}

/// Finds the town nearest to the phone once per app start, only when the
/// location permission was already given. The location never leaves the
/// phone.
class MunicipioCercanoCubit extends Cubit<MunicipioCercanoState> {
  MunicipioCercanoCubit(this._catalog, this._location)
    : super(const MunicipioCercanoState());

  final MunicipiosCatalog _catalog;
  final DeviceLocation _location;
  bool _revisado = false;

  Future<void> revisar() async {
    if (_revisado) return;
    _revisado = true;
    final punto = await ubicacionSinPreguntar(_location);
    if (punto == null) return;
    final municipios = await _catalog.cargar();
    if (isClosed) return;
    emit(MunicipioCercanoState(cercano: municipios.cercano(punto)));
  }
}

/// The nearby town to offer on Hoy: not the chosen one and not the last one
/// the person said no to.
Municipio? municipioSugerido(SettingsState settings, Municipio? cercano) {
  if (!settings.loaded || cercano == null) return null;
  if (cercano.codigo == settings.municipioElegido?.codigo) return null;
  if (cercano.codigo == settings.municipioDescartado) return null;
  return cercano;
}
