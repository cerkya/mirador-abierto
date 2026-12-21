import 'package:flutter_bloc/flutter_bloc.dart';

import 'clinicas_api.dart';
import 'clinicas_copy.dart';
import 'clinicas_state.dart';

final _letras = RegExp(r'\p{L}', unicode: true);
final _soloNumero = RegExp(r'^[\d.\s-]+$');
const _largosValidos = {9, 10, 12};
const _maxLargo = 60;

String _limpio(String texto) => texto.replaceAll(RegExp(r'\s+'), ' ').trim();

bool _corto(String texto) => _letras.allMatches(texto).length < 3;

String? _avisoConsulta(String q) {
  if (_soloNumero.hasMatch(q)) {
    final digitos = q.replaceAll(RegExp(r'\D'), '').length;
    return _largosValidos.contains(digitos) ? null : clinicasNumeroMessage;
  }
  return _corto(q) ? clinicasNombreCortoMessage : null;
}

/// Checks a health provider in the REPS. Nothing it searches is saved.
class ClinicasCubit extends Cubit<ClinicasState> {
  ClinicasCubit(this._api) : super(const ClinicasState());

  final ClinicasApi _api;

  Future<void> buscar(String consulta, {String municipio = ''}) async {
    final entera = _limpio(consulta);
    final q = entera.length > _maxLargo
        ? entera.substring(0, _maxLargo).trimRight()
        : entera;
    final lugar = _limpio(municipio);
    final aviso =
        _avisoConsulta(q) ??
        (lugar.isNotEmpty && _corto(lugar)
            ? clinicasMunicipioCortoMessage
            : null);
    if (aviso != null) {
      emit(state.copyWith(aviso: aviso));
      return;
    }
    emit(state.copyWith(status: ClinicasStatus.buscando, consulta: q));
    try {
      final busqueda = await _api.buscar(
        q,
        municipio: lugar.isEmpty ? null : lugar,
      );
      if (isClosed) return;
      emit(
        state.copyWith(
          status: busqueda.resultados.isEmpty
              ? ClinicasStatus.noEncontrada
              : ClinicasStatus.encontrada,
          busqueda: busqueda,
        ),
      );
    } on ClinicasOffline {
      if (!isClosed) emit(state.copyWith(status: ClinicasStatus.offline));
    } on ClinicasServerError {
      if (!isClosed) emit(state.copyWith(status: ClinicasStatus.failure));
    }
  }
}
