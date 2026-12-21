import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../hoy/hoy_copy.dart';
import '../paraderos/device_location.dart';
import 'municipio.dart';

class MunicipioPickerState extends Equatable {
  const MunicipioPickerState({
    this.texto = '',
    this.resultados = const [],
    this.ubicando = false,
    this.problema,
    this.ubicado,
  });

  final String texto;
  final List<Municipio> resultados;
  final bool ubicando;

  /// Why the phone could not say where the person is, after they asked.
  final UbicacionProblema? problema;

  /// The town nearest to the person, after they asked.
  final Municipio? ubicado;

  @override
  List<Object?> get props => [texto, resultados, ubicando, problema, ubicado];
}

/// Finds a town by name or by the phone's location.
class MunicipioPickerCubit extends Cubit<MunicipioPickerState> {
  MunicipioPickerCubit(this._catalog, this._location)
    : super(const MunicipioPickerState());

  final MunicipiosCatalog _catalog;
  final DeviceLocation _location;

  Future<void> buscar(String texto) async {
    final municipios = await _catalog.cargar();
    if (isClosed) return;
    emit(
      MunicipioPickerState(
        texto: texto,
        resultados: municipios.buscar(texto),
        ubicado: state.ubicado,
      ),
    );
  }

  Future<void> usarUbicacion() async {
    if (state.ubicando) return;
    emit(
      MunicipioPickerState(
        texto: state.texto,
        resultados: state.resultados,
        ubicando: true,
      ),
    );
    final ubicacion = await ubicacionActual(_location);
    final municipios = await _catalog.cargar();
    if (isClosed) return;
    final punto = ubicacion.punto;
    emit(
      MunicipioPickerState(
        texto: state.texto,
        resultados: state.resultados,
        problema: ubicacion.problema,
        ubicado: punto == null ? null : municipios.cercano(punto),
      ),
    );
  }

  Future<void> abrirAjustes() => _location.openSettings();
}
