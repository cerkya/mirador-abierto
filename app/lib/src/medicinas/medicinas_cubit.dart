import 'package:flutter_bloc/flutter_bloc.dart';

import 'medicina_catalog.dart';
import 'medicina_models.dart';
import 'medicinas_state.dart';
import 'registro_ocr.dart';

class MedicinasCubit extends Cubit<MedicinasState> {
  MedicinasCubit(this._catalog, {this._lector = const CamaraLectorDeCaja()})
    : super(const MedicinasState());

  final MedicinaCatalog _catalog;
  final LectorDeCaja _lector;
  MedicinaIndex? _index;
  bool _loading = false;

  /// Opens the catalog the first time the medicine check is shown.
  Future<void> ensureLoaded() async {
    if (_index != null || _loading || state.status != MedicinasStatus.idle) {
      return;
    }
    await load();
  }

  Future<void> load() async {
    if (_loading) return;
    _loading = true;
    try {
      emit(const MedicinasState(status: MedicinasStatus.loading));
      _index = await _catalog.stored();
      if (isClosed) return;
      if (_index != null) _openForm();
      final refresh = await _catalog.refresh();
      if (isClosed) return;
      switch (refresh) {
        case CatalogUpdated(:final index):
          _index = index;
          _openForm();
        case CatalogUnreachable() when _index == null:
          emit(const MedicinasState(status: MedicinasStatus.offline));
        case CatalogFailed() when _index == null:
          emit(const MedicinasState(status: MedicinasStatus.failure));
        case CatalogUnchanged() || CatalogSkipped() when _index == null:
          emit(const MedicinasState(status: MedicinasStatus.failure));
        default:
      }
    } finally {
      _loading = false;
    }
  }

  void _openForm() {
    final generado = _index?.generado;
    if (state.status == MedicinasStatus.loading ||
        state.status == MedicinasStatus.idle) {
      emit(MedicinasState(status: MedicinasStatus.form, generado: generado));
    } else {
      emit(state.copyWith(generado: generado));
    }
  }

  Future<void> retry() => load();

  Future<void> search(String raw) async {
    final index = _index;
    final q = raw.trim();
    if (index == null || q.isEmpty) return;
    _show(index, q, index.search(q));
  }

  /// Photographs the box and checks the first registro the catalog knows.
  Future<void> escanear() async {
    final index = _index;
    if (index == null || state.status == MedicinasStatus.reading) return;
    final generado = index.generado;
    emit(MedicinasState(status: MedicinasStatus.reading, generado: generado));
    final lectura = await _lector.leer();
    if (isClosed) return;
    final registros = switch (lectura) {
      LecturaLeida(:final texto) => registrosEnTexto(texto),
      _ => const <String>[],
    };
    if (registros.isEmpty) {
      emit(
        MedicinasState(
          status: MedicinasStatus.form,
          generado: generado,
          aviso: switch (lectura) {
            LecturaLeida() => medicinasScanNothingMessage,
            LecturaFallida() => medicinasScanFailedMessage,
            LecturaCancelada() => null,
          },
        ),
      );
      return;
    }
    for (final registro in registros) {
      final found = index.search(registro);
      if (found.items.isNotEmpty) return _show(index, registro, found);
    }
    _show(index, registros.first, const MedicinaSearch([], 0));
  }

  void _show(MedicinaIndex index, String q, MedicinaSearch found) {
    final generado = index.generado;
    if (found.items.isEmpty) {
      emit(
        MedicinasState(
          status: MedicinasStatus.noResult,
          query: q,
          generado: generado,
        ),
      );
    } else if (found.total == 1) {
      emit(
        MedicinasState(
          status: MedicinasStatus.verdict,
          query: q,
          selected: found.items.first,
          generado: generado,
        ),
      );
    } else {
      emit(
        MedicinasState(
          status: MedicinasStatus.results,
          query: q,
          results: found.items,
          total: found.total,
          generado: generado,
        ),
      );
    }
  }

  Future<void> pick(Medicina medicina) async {
    emit(
      MedicinasState(
        status: MedicinasStatus.verdict,
        query: state.query,
        selected: medicina,
        generado: state.generado,
      ),
    );
  }

  void reset() {
    if (_index == null) return;
    emit(
      MedicinasState(status: MedicinasStatus.form, generado: _index!.generado),
    );
  }
}
