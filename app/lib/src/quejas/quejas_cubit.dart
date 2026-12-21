import 'package:flutter_bloc/flutter_bloc.dart';

import 'peticion.dart';
import 'queja_tema.dart';
import 'quejas_borrador.dart';
import 'quejas_state.dart';

/// Holds the Quejas flow. Only the theme, the story, the request and the
/// filing date are kept on the phone; the name, cédula and address never are.
class QuejasCubit extends Cubit<QuejasState> {
  QuejasCubit(this._now, this._borradores)
    : super(QuejasState(hoy: _today(_now)));

  final DateTime Function() _now;
  final QuejasBorradores _borradores;

  static DateTime _today(DateTime Function() now) {
    final d = now();
    return DateTime(d.year, d.month, d.day);
  }

  Future<void> cargar() async {
    final borrador = await _borradores.leer();
    if (isClosed || borrador == null || state.step != QuejasStep.temas) return;
    emit(
      QuejasState(
        hoy: _today(_now),
        step: QuejasStep.preguntas,
        tema: borrador.tema,
        hechos: borrador.hechos,
        peticion: borrador.peticion,
        radicacion: borrador.radicacion,
      ),
    );
  }

  void _guardar() {
    final tema = state.tema;
    if (tema == null) return;
    if (state.hechos.trim().isEmpty && state.peticion.trim().isEmpty) return;
    _borradores.guardar(
      Borrador(
        tema: tema,
        hechos: state.hechos,
        peticion: state.peticion,
        radicacion: state.radicacion,
      ),
    );
  }

  void elegirTema(QuejaTema tema) =>
      emit(QuejasState(hoy: _today(_now), step: QuejasStep.como, tema: tema));

  void empezarCarta() => emit(state.copyWith(step: QuejasStep.preguntas));

  void escribir({
    String? nombre,
    String? documento,
    String? hechos,
    String? peticion,
    String? direccion,
    String? entidad,
    String? radicado,
  }) {
    emit(
      state.copyWith(
        entidad: entidad,
        radicado: radicado,
        nombre: nombre,
        documento: documento,
        hechos: hechos,
        peticion: peticion,
        direccion: direccion,
      ),
    );
    _guardar();
  }

  void _armar(QuejasStep step) {
    if (!state.puedeArmar) return;
    emit(
      state.copyWith(
        step: step,
        carta: armarPeticion(
          tema: state.tema!,
          nombre: state.nombre,
          documento: state.documento,
          hechos: state.hechos,
          peticion: state.peticion,
          direccion: state.direccion,
          entidad: state.entidad,
          fecha: _today(_now),
        ),
      ),
    );
    _guardar();
  }

  void armar() => _armar(QuejasStep.carta);

  void radicar() => _armar(QuejasStep.radicar);

  void seguirARadicar() => emit(state.copyWith(step: QuejasStep.radicar));

  void verCarta() => emit(state.copyWith(step: QuejasStep.carta));

  void verTutela() => emit(state.copyWith(step: QuejasStep.tutela));

  void editarCarta(String carta) => emit(state.copyWith(carta: carta));

  void cambiarRadicacion(DateTime fecha) {
    emit(
      state.copyWith(radicacion: DateTime(fecha.year, fecha.month, fecha.day)),
    );
    _guardar();
  }

  void cambiarRespuestas() => emit(state.copyWith(step: QuejasStep.preguntas));

  /// One step back; on the router it does nothing.
  void atras() => switch (state.step) {
    QuejasStep.temas => null,
    QuejasStep.como => emit(QuejasState(hoy: _today(_now))),
    QuejasStep.tutela =>
      state.tema == null
          ? emit(QuejasState(hoy: _today(_now)))
          : emit(state.copyWith(step: QuejasStep.como)),
    QuejasStep.radicar => emit(state.copyWith(step: QuejasStep.preguntas)),
    QuejasStep.preguntas => emit(state.copyWith(step: QuejasStep.como)),
    QuejasStep.carta => emit(state.copyWith(step: QuejasStep.preguntas)),
  };

  /// Forgets the theme, the answers, the letter and the saved draft.
  void borrar() {
    emit(QuejasState(hoy: _today(_now)));
    _borradores.borrar();
  }
}
