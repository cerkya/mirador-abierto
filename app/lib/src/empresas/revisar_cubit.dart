import 'package:flutter_bloc/flutter_bloc.dart';

import 'empresa_models.dart';
import 'empresas_api.dart';
import 'revisar_state.dart';

final _separators = RegExp(r'[\s.\-]');
final _numeric = RegExp(r'^[\d\s.\-]+$');
final _companyNit = RegExp(r'^[89]\d{8}$');
final _withCheckDigit = RegExp(r'^[\d.\s]+-\s*\d$');

String? _searchTermOrNullIfNotCompanyNit(String typed) {
  if (!_numeric.hasMatch(typed)) return typed;
  final base = _withCheckDigit.hasMatch(typed)
      ? typed.substring(0, typed.lastIndexOf('-'))
      : typed;
  final digits = base.replaceAll(_separators, '');
  return _companyNit.hasMatch(digits) ? digits : null;
}

class RevisarCubit extends Cubit<RevisarState> {
  RevisarCubit(this._api) : super(const RevisarState());

  final EmpresasApi _api;
  int _ticket = 0;
  Future<void> Function()? _again;

  Future<void> search(String raw) async {
    final typed = raw.trim();
    if (typed.isEmpty) return;
    final q = _searchTermOrNullIfNotCompanyNit(typed);
    if (q == null) {
      _ticket++;
      _again = null;
      emit(RevisarState(status: RevisarStatus.invalid, query: typed));
      return;
    }
    _again = () => search(q);
    final ticket = ++_ticket;
    emit(RevisarState(status: RevisarStatus.loading, query: q));
    try {
      final found = await _api.buscar(q);
      if (isClosed || ticket != _ticket) return;
      if (found.isEmpty) {
        emit(RevisarState(status: RevisarStatus.noResult, query: q));
      } else if (found.length == 1) {
        await _verify(found.first, ticket);
      } else {
        emit(
          RevisarState(
            status: RevisarStatus.candidates,
            query: q,
            candidates: found,
          ),
        );
      }
    } on Object catch (error) {
      _fail(error, ticket);
    }
  }

  Future<void> pick(Empresa empresa) async {
    _again = () => pick(empresa);
    await _verify(empresa, ++_ticket);
  }

  Future<void> _verify(Empresa empresa, int ticket) async {
    final query = state.query;
    emit(
      RevisarState(
        status: RevisarStatus.loading,
        query: query,
        nombre: empresa.nombre,
      ),
    );
    try {
      final verificacion = await _api.verificar(empresa.nit);
      if (isClosed || ticket != _ticket) return;
      emit(
        RevisarState(
          status: RevisarStatus.verdict,
          query: query,
          nombre: empresa.nombre,
          verificacion: verificacion,
        ),
      );
    } on Object catch (error) {
      _fail(error, ticket);
    }
  }

  void _fail(Object error, int ticket) {
    if (isClosed || ticket != _ticket) return;
    emit(
      RevisarState(
        status: error is EmpresasOffline
            ? RevisarStatus.offline
            : RevisarStatus.failure,
        query: state.query,
        nombre: state.nombre,
      ),
    );
  }

  Future<void> retry() => _again?.call() ?? Future.value();

  void reset() {
    _ticket++;
    _again = null;
    emit(const RevisarState());
  }
}
