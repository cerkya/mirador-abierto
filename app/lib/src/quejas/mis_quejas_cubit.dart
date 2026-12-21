import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../medicinas/recordatorios.dart';
import 'dias_habiles.dart';
import 'mis_quejas.dart';
import 'peticion.dart';
import 'queja_tema.dart';

const misQuejasTitle = 'Mis quejas';
const misQuejasPrivacidad =
    'Se guardan solo en tu celular: el tema, a quién la enviaste, el radicado '
    'y la fecha. Nunca tu nombre, tu cédula ni tu carta.';
const quejaGuardadaMessage = 'Listo. La verás en Quejas, con su plazo.';
const quejaSinPermisoMessage =
    'Para recordarte el plazo necesitamos permiso de notificaciones. Actívalo '
    'en los ajustes del teléfono.';
const quejaAvisoTitulo = 'Hoy vence el plazo de tu queja';
const quejaAvisoCuerpo = 'Abre Mirador para ver si ya te respondieron.';
const quejaRespondidaMessage = 'Qué bueno. Quedó en tu lista como resuelta.';
const quejaQuitadaMessage = 'Quitamos esa queja de tu lista.';

String quejaPlazoTexto(QuejaEnviada q) =>
    'La radicaste el ${fechaEnPalabras(q.radicacion, conDia: false)}. Te '
    'deben responder a más tardar el ${fechaEnPalabras(q.plazo)}.';

String quejaRestanteTexto(QuejaEnviada q, DateTime hoy) =>
    plazoRestante(hoy: hoy, plazo: q.plazo, vigilante: q.tema.entidad);

class MisQuejasState extends Equatable {
  const MisQuejasState({
    required this.hoy,
    this.items = const [],
    this.respondidas = const [],
    this.aviso,
  });

  final DateTime hoy;

  /// The filed petitions, the nearest deadline first.
  final List<QuejaEnviada> items;

  /// The petitions the person marked as answered, the latest first.
  final List<QuejaEnviada> respondidas;

  /// What happened with the last change, read aloud and shown once.
  final String? aviso;

  bool vencida(QuejaEnviada q) =>
      q.plazo.isBefore(DateTime(hoy.year, hoy.month, hoy.day));

  /// What Escuchar reads for the list.
  String get spoken => [
    '$misQuejasTitle.',
    for (final q in items)
      '${q.tema.titulo}. Para ${q.destino}. ${quejaPlazoTexto(q)} '
          '${quejaRestanteTexto(q, hoy)}',
  ].join(' ');

  @override
  List<Object?> get props => [hoy, items, respondidas, aviso];
}

/// The notification id of a queja's deadline, apart from the medicine ones.
int quejaAvisoId(int id) => 1000000000 + id;

class MisQuejasCubit extends Cubit<MisQuejasState> {
  MisQuejasCubit(this._store, this._now, [this._avisador])
    : super(MisQuejasState(hoy: _today(_now)));

  final MisQuejasStore _store;
  final Avisador? _avisador;
  final DateTime Function() _now;

  static DateTime _today(DateTime Function() now) {
    final d = now();
    return DateTime(d.year, d.month, d.day);
  }

  static List<QuejaEnviada> _ordenadas(Iterable<QuejaEnviada> quejas) =>
      [...quejas]..sort((a, b) {
        final porPlazo = a.plazo.compareTo(b.plazo);
        return porPlazo != 0 ? porPlazo : a.id.compareTo(b.id);
      });

  static List<QuejaEnviada> _pendientes(Iterable<QuejaEnviada> quejas) =>
      _ordenadas(quejas.where((q) => q.respondida == null));

  static List<QuejaEnviada> _resueltas(Iterable<QuejaEnviada> quejas) =>
      [...quejas.where((q) => q.respondida != null)]..sort((a, b) {
        final porDia = b.respondida!.compareTo(a.respondida!);
        return porDia != 0 ? porDia : b.id.compareTo(a.id);
      });

  MisQuejasState _estado(List<QuejaEnviada> todas, {String? aviso}) =>
      MisQuejasState(
        hoy: _today(_now),
        items: _pendientes(todas),
        respondidas: _resueltas(todas),
        aviso: aviso,
      );

  List<QuejaEnviada> get _todas => [...state.items, ...state.respondidas];

  Future<void> cargar() async {
    final todas = await _store.leer();
    if (isClosed) return;
    emit(_estado(todas));
  }

  /// Keeps a petition filed on [radicacion] to follow its deadline.
  Future<void> guardar({
    required QuejaTema tema,
    required DateTime radicacion,
    String entidad = '',
    String radicado = '',
  }) async {
    String? limpio(String v) {
      final t = v.replaceAll(RegExp(r'\s+'), ' ').trim();
      return t.isEmpty ? null : t;
    }

    final nueva = QuejaEnviada(
      id: _todas.fold(0, (max, q) => q.id > max ? q.id : max) + 1,
      tema: tema,
      radicacion: DateTime(radicacion.year, radicacion.month, radicacion.day),
      entidad: limpio(entidad),
      radicado: limpio(radicado),
    );
    final todas = [..._todas, nueva];
    await _store.guardar(todas);
    final conPermiso = await _permisoParaAvisarDelPlazo(nueva);
    if (!isClosed) {
      emit(
        _estado(
          todas,
          aviso: conPermiso
              ? quejaGuardadaMessage
              : '$quejaGuardadaMessage $quejaSinPermisoMessage',
        ),
      );
    }
  }

  Future<bool> _permisoParaAvisarDelPlazo(QuejaEnviada queja) async {
    final avisador = _avisador;
    if (avisador == null) return true;
    try {
      final plazo = queja.plazo;
      final cuando = DateTime(plazo.year, plazo.month, plazo.day, 9);
      if (!cuando.isAfter(_now())) return true;
      if (!await avisador.pedirPermiso()) return false;
      await avisador.programarUnico(
        AvisoUnico(
          id: quejaAvisoId(queja.id),
          cuando: cuando,
          titulo: quejaAvisoTitulo,
          cuerpo: quejaAvisoCuerpo,
        ),
      );
    } on Object {
      return true;
    }
    return true;
  }

  Future<void> _olvidar(QuejaEnviada queja) async {
    try {
      await _avisador?.cancelarUnico(quejaAvisoId(queja.id));
    } on Object {
      return;
    }
  }

  /// Marks a petition as answered: it leaves the pending list, its reminder
  /// is cancelled and it stays as a resolved row.
  Future<void> responder(QuejaEnviada queja) async {
    final hoy = _today(_now);
    final todas = [
      for (final q in _todas) q.id == queja.id ? q.conRespuesta(hoy) : q,
    ];
    await _store.guardar(todas);
    await _olvidar(queja);
    if (!isClosed) emit(_estado(todas, aviso: quejaRespondidaMessage));
  }

  /// Forgets a petition, once it was answered or is no longer followed.
  Future<void> quitar(QuejaEnviada queja) async {
    final todas = [
      for (final q in _todas)
        if (q.id != queja.id) q,
    ];
    await _store.guardar(todas);
    await _olvidar(queja);
    if (!isClosed) emit(_estado(todas, aviso: quejaQuitadaMessage));
  }
}
