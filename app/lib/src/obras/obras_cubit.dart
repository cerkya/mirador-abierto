import 'package:flutter_bloc/flutter_bloc.dart';

import 'obra.dart';
import 'obra_seguida.dart';
import 'obras_api.dart';
import 'obras_copy.dart';
import 'obras_seguidas.dart';
import 'obras_state.dart';
import 'plata.dart';

final _letras = RegExp(r'\p{L}', unicode: true);

String? _limpio(String texto) {
  final limpio = texto.replaceAll(RegExp(r'\s+'), ' ').trim();
  return _letras.allMatches(limpio).length < 3 ? null : limpio;
}

class ObrasCubit extends Cubit<ObrasState> {
  ObrasCubit(this._api, this._store) : super(const ObrasState());

  final ObrasApi _api;
  final ObrasSeguidasStore _store;

  /// Reads the followed works, then asks the server for their current state.
  /// What changed stays marked until the person says they saw it.
  Future<void> cargar() async {
    final seguidas = _ordenadas(await _store.leer());
    if (isClosed) return;
    emit(state.copyWith(seguidas: seguidas));
    if (seguidas.isEmpty) return;
    final List<Obra> frescas;
    try {
      frescas = await _api.refrescar([for (final s in seguidas) s.id]);
    } on ObrasException {
      if (!isClosed) emit(state.copyWith(aviso: obrasRefrescoFallidoMessage));
      return;
    }
    final porId = {for (final o in frescas) o.id: o};
    final actualizadas = _ordenadas([
      for (final s in state.seguidas)
        if (porId[s.id] case final fresca?) s.conActual(fresca) else s,
    ]);
    await _store.guardar(actualizadas);
    if (!isClosed) emit(state.copyWith(seguidas: actualizadas));
  }

  /// Marks what changed in [seguida] as seen.
  Future<void> visto(ObraSeguida seguida) async {
    final seguidas = _ordenadas([
      for (final s in state.seguidas) s.id == seguida.id ? s.vistaAhora : s,
    ]);
    await _store.guardar(seguidas);
    if (!isClosed) emit(state.copyWith(seguidas: seguidas));
  }

  static List<ObraSeguida> _ordenadas(List<ObraSeguida> seguidas) => [
    for (final s in seguidas)
      if (s.cambios.isNotEmpty) s,
    for (final s in seguidas)
      if (s.cambios.isEmpty) s,
  ];

  Future<void> buscar(String ciudad, {String palabra = ''}) async {
    final lugar = _limpio(ciudad);
    if (lugar == null) {
      emit(state.copyWith(aviso: obrasCiudadCortaMessage));
      return;
    }
    final palabraLimpia = palabra.trim().isEmpty ? '' : _limpio(palabra);
    if (palabraLimpia == null) {
      emit(state.copyWith(aviso: obrasPalabraCortaMessage));
      return;
    }
    emit(
      state.copyWith(
        status: ObrasStatus.buscando,
        ciudad: lugar,
        sinPlata: true,
        plataFallo: false,
      ),
    );
    final plataPedida = _plata(lugar);
    try {
      final obras = await _api.buscar(lugar, palabra: palabraLimpia);
      final plata = await plataPedida;
      if (isClosed) return;
      emit(
        state.copyWith(
          status: obras.isEmpty ? ObrasStatus.vacio : ObrasStatus.resultados,
          resultados: obras,
          plata: plata.plata,
          plataFallo: plata.fallo,
        ),
      );
    } on ObrasOffline {
      if (!isClosed) emit(state.copyWith(status: ObrasStatus.offline));
    } on ObrasServerError {
      if (!isClosed) emit(state.copyWith(status: ObrasStatus.failure));
    }
  }

  /// Shows the work [id] alone, as when a shared link opens the app.
  Future<void> abrir(String id) async {
    emit(
      state.copyWith(
        status: ObrasStatus.buscando,
        sinPlata: true,
        plataFallo: false,
      ),
    );
    try {
      final obras = await _api.refrescar([id]);
      if (isClosed) return;
      final obra = obras.where((o) => o.id == id).toList();
      emit(
        obra.isEmpty
            ? state.copyWith(
                status: ObrasStatus.inicio,
                resultados: const [],
                aviso: obraNoEncontradaMessage,
              )
            : state.copyWith(
                status: ObrasStatus.resultados,
                ciudad: obra.first.ciudad,
                resultados: obra,
              ),
      );
    } on ObrasOffline {
      if (!isClosed) emit(state.copyWith(status: ObrasStatus.offline));
    } on ObrasServerError {
      if (!isClosed) emit(state.copyWith(status: ObrasStatus.failure));
    }
  }

  Future<({Plata? plata, bool fallo})> _plata(String lugar) async {
    try {
      return (plata: await _api.plata(lugar), fallo: false);
    } on ObrasException {
      return (plata: null, fallo: true);
    }
  }

  Future<void> seguir(Obra obra) async {
    if (state.sigue(obra)) return;
    final seguidas = _ordenadas([ObraSeguida.nueva(obra), ...state.seguidas]);
    await _store.guardar(seguidas);
    if (!isClosed) {
      emit(state.copyWith(seguidas: seguidas, aviso: obraSeguidaMessage));
    }
  }

  Future<void> dejar(Obra obra) async {
    final seguidas = [
      for (final s in state.seguidas)
        if (s.id != obra.id) s,
    ];
    await _store.guardar(seguidas);
    if (!isClosed) {
      emit(state.copyWith(seguidas: seguidas, aviso: obraDejadaMessage));
    }
  }
}
