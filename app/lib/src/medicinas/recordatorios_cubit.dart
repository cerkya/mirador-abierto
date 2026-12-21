import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'recordatorios.dart';

const recordatorioSinPermisoMessage =
    'Para recordarte necesitamos permiso de notificaciones. Actívalo en los '
    'ajustes del celular e intenta otra vez.';
const recordatoriosPrivacidad =
    'Te avisamos todos los días a esa hora. El recordatorio se guarda solo en '
    'tu celular.';

const recordatorioInexactoMessage =
    'Puede llegar hasta una hora tarde. Para que llegue a la hora exacta, '
    'activa «Alarmas y recordatorios» para Mirador.';

String recordatorioGuardadoMessage(Recordatorio r) =>
    'Listo. Te avisamos todos los días: ${unirHoras(r.horas)}';

class RecordatoriosState extends Equatable {
  const RecordatoriosState({
    this.items = const [],
    this.aviso,
    this.exacta = true,
  });

  final List<Recordatorio> items;

  /// Whether the phone lets reminders ring at the exact minute.
  final bool exacta;

  /// What happened with the last change, read aloud and shown once.
  final String? aviso;

  Recordatorio? de(String medicina) {
    for (final r in items) {
      if (r.medicina == medicina) return r;
    }
    return null;
  }

  @override
  List<Object?> get props => [items, aviso, exacta];
}

class RecordatoriosCubit extends Cubit<RecordatoriosState> {
  RecordatoriosCubit(this._store, this._avisador)
    : super(const RecordatoriosState());

  final RecordatoriosStore _store;
  final Avisador _avisador;

  Future<void> cargar() async {
    final items = await _store.leer();
    final exacta = items.isEmpty || await _avisador.horaExacta();
    if (isClosed) return;
    emit(RecordatoriosState(items: items, exacta: exacta));
  }

  /// Sets a daily reminder for [medicina], replacing the one it had.
  Future<bool> guardar(String medicina, Iterable<HoraDelDia> horas) async {
    final sorted = horas.toSet().toList()..sort();
    if (sorted.isEmpty || sorted.length > Recordatorio.maxHoras) return false;
    if (!await _avisador.pedirPermiso()) {
      if (!isClosed) {
        emit(
          RecordatoriosState(
            items: state.items,
            aviso: recordatorioSinPermisoMessage,
            exacta: state.exacta,
          ),
        );
      }
      return false;
    }
    final previous = state.de(medicina);
    if (previous != null) await _avisador.cancelar(previous);
    final recordatorio = Recordatorio(
      id: previous?.id ?? _nextId(),
      medicina: medicina,
      horas: sorted,
    );
    await _avisador.programar(recordatorio);
    final items = [
      for (final r in state.items)
        if (r.medicina != medicina) r,
      recordatorio,
    ];
    await _store.guardar(items);
    final exacta = await _avisador.horaExacta();
    if (!isClosed) {
      emit(
        RecordatoriosState(
          items: items,
          aviso: recordatorioGuardadoMessage(recordatorio),
          exacta: exacta,
        ),
      );
    }
    return true;
  }

  Future<void> quitar(Recordatorio recordatorio) async {
    await _avisador.cancelar(recordatorio);
    final items = [
      for (final r in state.items)
        if (r.id != recordatorio.id) r,
    ];
    await _store.guardar(items);
    if (!isClosed) {
      emit(RecordatoriosState(items: items, exacta: state.exacta));
    }
  }

  /// Asks the phone for exact reminders and, once allowed, sets every
  /// reminder again so it rings on the minute.
  Future<void> activarHoraExacta() async {
    if (!await _avisador.pedirHoraExacta()) return;
    for (final r in state.items) {
      await _avisador.cancelar(r);
      await _avisador.programar(r);
    }
    if (!isClosed) {
      emit(RecordatoriosState(items: state.items, aviso: state.aviso));
    }
  }

  int _nextId() => state.items.fold(0, (max, r) => r.id > max ? r.id : max) + 1;
}
