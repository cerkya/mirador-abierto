import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../lugares/sitio.dart';

import '../paraderos/geo.dart';
import '../paraderos/paradero.dart';
import '../paraderos/paraderos_cubit.dart';
import '../paraderos/paraderos_state.dart';
import 'recientes_store.dart';
import 'rutas_api.dart';
import 'rutas_models.dart';
import 'rutas_state.dart';
import 'rutas_vista.dart';

/// How old an answer can be when the app comes back before it is asked again.
const rutasVigencia = Duration(minutes: 5);

/// The clock never asks again sooner than this after the last request.
const rutasEspera = Duration(minutes: 1);

/// The stop-to-stop planner. It reads Moverme's stops and launch stop but
/// never changes them: only [usarMiUbicacion] goes through Moverme. The
/// places file comes through [sitios]; with none the planner lists stops only.
/// [sitiosEstado] tells a first download from a failed one while there is no
/// file; with none the planner treats a missing file as still downloading.
class RutasCubit extends Cubit<RutasState> {
  RutasCubit({
    required ParaderosCubit paraderos,
    required this.api,
    RecientesRutasStore? recientes,
    ValueListenable<SitiosIndex?>? sitios,
    ValueListenable<SitiosEstado>? sitiosEstado,
    this.reintentarSitios,
    DateTime Function()? now,
  }) : _paraderos = paraderos,
       _recientes = recientes ?? MemoryRecientesRutasStore(),
       _sitios = sitios,
       _sitiosEstado = sitiosEstado,
       now = now ?? DateTime.now,
       super(RutasState(sitios: _estadoDe(sitios, sitiosEstado))) {
    _sub = paraderos.stream.listen((_) => _seguir());
    sitios?.addListener(_alLlegarSitios);
    sitiosEstado?.addListener(_alCambiarEstado);
  }

  final ParaderosCubit _paraderos;
  final RecientesRutasStore _recientes;
  final ValueListenable<SitiosIndex?>? _sitios;
  final ValueListenable<SitiosEstado>? _sitiosEstado;

  /// Asks for the places file again; called on a search while it is missing.
  final VoidCallback? reintentarSitios;

  /// The planner on the server; with none the planner stays hidden.
  final RutasApi? api;

  /// The clock the options are compared with.
  final DateTime Function() now;

  late final StreamSubscription<ParaderosState> _sub;
  Future<void>? _preparing;
  bool _preparado = false;
  List<String> _ids = const [];
  int _pedido = 0;
  DateTime? _pedida;
  DateTime? _respondida;

  /// Moverme's stops as the planner shows them now.
  ParaderosState get paraderos => _paraderos.state;

  /// Reads the stops file and the recent destinations, once.
  Future<void> prepare() => _preparing ??= _prepare().whenComplete(() {
    _preparado = true;
  });

  Future<void> _prepare() async {
    await _paraderos.ensureLoaded();
    _ids = await _recientes.leer();
    if (isClosed) return;
    emit(
      state.copyWith(
        disponible: api != null && _paraderos.index != null,
        sitios: _estadoSitios(),
        recientes: _resolver(_ids),
      ),
    );
  }

  /// Starts the planner, «Desde» on Moverme's stop. With [hasta], a recent
  /// destination, it plans at once; [sitio] is the place [hasta] stands for.
  Future<void> abrir({Paradero? hasta, Sitio? sitio}) async {
    if (!_preparado) await prepare();
    if (isClosed) return;
    _pedido++;
    final (desde, persona) = _porDefecto();
    emit(
      RutasState(
        disponible: state.disponible,
        sitios: state.sitios,
        recientes: state.recientes,
        desde: desde,
        persona: persona,
        hasta: hasta,
        hastaSitio: hasta == null ? null : sitio,
      ),
    );
    if (hasta == null) {
      editar(RutasCampo.hasta);
    } else {
      await _guardarReciente(hasta, sitio);
      await _planear();
    }
  }

  /// Opens the search for one end of the trip.
  void editar(RutasCampo campo) => emit(
    state.copyWith(editando: () => campo, texto: '', encontrados: const []),
  );

  /// Closes the search without choosing, back to the plan as it was.
  void cancelarEdicion() => emit(
    state.copyWith(editando: () => null, texto: '', encontrados: const []),
  );

  /// Lists the places that match [texto], on the phone only.
  void escribir(String texto) {
    if (_sitiosEstado?.value == SitiosEstado.sinDatos) {
      reintentarSitios?.call();
    }
    final index = _paraderos.index;
    emit(
      state.copyWith(
        texto: texto,
        encontrados: index == null
            ? const []
            : index.searchPlaces(texto, sitios: _sitios?.value),
      ),
    );
  }

  /// [lugar] becomes the end being typed, as the place [sitio] when one was
  /// chosen; with both ends set it plans.
  Future<void> elegir(Paradero lugar, {Sitio? sitio}) async {
    switch (state.editando) {
      case RutasCampo.hasta:
        emit(
          state.copyWith(
            hasta: () => lugar,
            hastaSitio: () => sitio,
            editando: () => null,
            texto: '',
          ),
        );
        await _guardarReciente(lugar, sitio);
        await _planear();
      case RutasCampo.desde:
        emit(
          state.copyWith(
            desde: () => lugar,
            desdeSitio: () => sitio,
            desdeSigue: false,
            persona: () => null,
            editando: () => null,
            texto: '',
          ),
        );
        await _planear();
      case null:
        return;
    }
  }

  /// Swaps both ends and plans again. «Desde» stops following Moverme.
  Future<void> intercambiar() async {
    if (state.desde == null && state.hasta == null) return;
    emit(
      state.copyWith(
        desde: () => state.hasta,
        desdeSitio: () => state.hastaSitio,
        hasta: () => state.desde,
        hastaSitio: () => state.desdeSitio,
        desdeSigue: false,
        persona: () => null,
        editando: () => null,
        texto: '',
      ),
    );
    await _planear();
  }

  /// «Usar mi ubicación»: the one app-wide action, asked through Moverme.
  Future<void> usarMiUbicacion() async {
    emit(state.copyWith(desdeSigue: true, editando: () => RutasCampo.desde));
    await _paraderos.useMyLocation();
    if (isClosed || _paraderos.state.status != ParaderosStatus.results) return;
    final (desde, persona) = _porDefecto();
    if (desde == null) return;
    emit(
      state.copyWith(
        desde: () => desde,
        desdeSitio: () => null,
        persona: () => persona,
        editando: () => null,
        texto: '',
      ),
    );
    await _planear();
  }

  Future<void> abrirAjustes() => _paraderos.openSettings();

  /// «Borrar recientes».
  Future<void> borrarRecientes() async {
    _ids = const [];
    emit(state.copyWith(recientes: const []));
    await _recientes.guardar(const []);
  }

  /// «Reintentar».
  Future<void> reintentar() => _planear();

  /// «Cambiar destino».
  void cambiarDestino() => editar(RutasCampo.hasta);

  /// The options the person can still catch now.
  List<OpcionVista> alcanzables() {
    final desde = state.desde;
    final hasta = state.hasta;
    if (state.paso != RutasPaso.listo || desde == null || hasta == null) {
      return const [];
    }
    return opcionesAlcanzables(
      state.opciones,
      ahora: now(),
      desde: desde,
      hasta: hasta,
      persona: state.persona ?? _origenSitio(),
      hastaSitio: state.hastaSitio,
      index: _paraderos.index,
    );
  }

  GeoPoint? _origenSitio() {
    final sitio = state.desdeSitio;
    if (sitio == null) return null;
    final fila = _paraderos.index?.lugarDeSitio(sitio);
    return fila?.minutosAPie == null ? null : sitio.punto;
  }

  /// Called every 30 seconds and when the app comes back ([alVolver]): asks
  /// again when no option is left, or when the answer is older than
  /// [rutasVigencia], at most once every [rutasEspera].
  Future<void> revisarReloj({bool alVolver = false}) async {
    if (state.paso != RutasPaso.listo || state.editando != null) return;
    final ya = now();
    final pedida = _pedida;
    if (pedida != null && ya.difference(pedida) < rutasEspera) return;
    final respondida = _respondida;
    final vieja =
        alVolver &&
        (respondida == null || ya.difference(respondida) >= rutasVigencia);
    if (vieja || alcanzables().isEmpty) await _planear();
  }

  Future<void> _planear() async {
    final desde = state.desde;
    final hasta = state.hasta;
    if (hasta == null) return editar(RutasCampo.hasta);
    if (desde == null) return editar(RutasCampo.desde);
    _pedido++;
    if (sonGemelos(desde, hasta)) {
      emit(
        state.copyWith(
          paso: RutasPaso.mismoParadero,
          opciones: const [],
          editando: () => null,
        ),
      );
      return;
    }
    final api = this.api;
    if (api == null) return;
    final pedido = _pedido;
    _pedida = now();
    emit(
      state.copyWith(
        paso: RutasPaso.cargando,
        opciones: const [],
        editando: () => null,
      ),
    );
    RutasState siguiente;
    try {
      final respuesta = await api.plan(desde.id, hasta.id);
      siguiente = respuesta.opciones.isEmpty
          ? state.copyWith(
              paso: switch (respuesta.motivo) {
                RutasMotivo.sinServicio => RutasPaso.sinServicio,
                RutasMotivo.aPie => RutasPaso.aPie,
                RutasMotivo.fueraDeCobertura => RutasPaso.fueraDeCobertura,
                RutasMotivo.sinRuta || null => RutasPaso.sinRuta,
              },
            )
          : state.copyWith(paso: RutasPaso.listo, opciones: respuesta.opciones);
    } on RutasOffline {
      siguiente = state.copyWith(paso: RutasPaso.offline);
    } on RutasParaderoNoEncontrado {
      siguiente = state.copyWith(paso: RutasPaso.fueraDeCobertura);
    } on RutasException {
      siguiente = state.copyWith(paso: RutasPaso.error);
    }
    if (isClosed || pedido != _pedido) return;
    _respondida = now();
    emit(siguiente);
  }

  void _seguir() {
    if (isClosed) return;
    final disponible = api != null && _paraderos.index != null;
    if (_preparado && disponible != state.disponible) {
      emit(state.copyWith(disponible: disponible, recientes: _resolver(_ids)));
    }
    if (!state.desdeSigue) return;
    final (desde, persona) = _porDefecto();
    if (desde == null) return;
    final otro = desde.id != state.desde?.id;
    if (!otro && persona == state.persona) return;
    emit(
      state.copyWith(
        desde: () => desde,
        desdeSitio: () => null,
        persona: () => persona,
      ),
    );
    final planeado = state.paso != RutasPaso.inicio;
    if (otro && planeado && state.editando == null && state.hasta != null) {
      unawaited(_planear());
    }
  }

  (Paradero?, GeoPoint?) _porDefecto() {
    final index = _paraderos.index;
    if (index == null) return (null, null);
    final moverme = _paraderos.state;
    final conUbicacion =
        moverme.status == ParaderosStatus.results &&
        moverme.originLabel == null &&
        moverme.results.isNotEmpty;
    final codigo =
        _paraderos.ultima?.codigo ??
        (conUbicacion ? moverme.results.first.paradero.id : null);
    final desde = codigo == null
        ? null
        : index.paraderos.where((p) => p.id == codigo).firstOrNull;
    if (desde == null) return (null, null);
    return (desde, conUbicacion ? moverme.origin : null);
  }

  Future<void> _guardarReciente(Paradero lugar, Sitio? sitio) async {
    _ids = conReciente(_ids, sitio?.id ?? lugar.id);
    emit(state.copyWith(recientes: _resolver(_ids)));
    await _recientes.guardar(_ids);
  }

  void _alLlegarSitios() {
    if (isClosed) return;
    emit(state.copyWith(sitios: _estadoSitios()));
    if (state.editando != null && state.texto.isNotEmpty) escribir(state.texto);
    if (!_preparado) return;
    emit(state.copyWith(recientes: _resolver(_ids)));
  }

  void _alCambiarEstado() {
    if (isClosed) return;
    emit(state.copyWith(sitios: _estadoSitios()));
  }

  SitiosEstado _estadoSitios() => _estadoDe(_sitios, _sitiosEstado);

  static SitiosEstado _estadoDe(
    ValueListenable<SitiosIndex?>? sitios,
    ValueListenable<SitiosEstado>? estado,
  ) => sitios?.value != null
      ? SitiosEstado.listo
      : estado?.value == SitiosEstado.sinDatos
      ? SitiosEstado.sinDatos
      : SitiosEstado.cargando;

  List<LugarEncontrado> _resolver(List<String> ids) {
    final index = _paraderos.index;
    if (index == null) return const [];
    final porId = {for (final p in index.paraderos) p.id: p};
    final sitios = {
      for (final s in _sitios?.value?.sitios ?? <Sitio>[]) s.id: s,
    };
    return [
      for (final id in ids)
        if (porId[id] case final Paradero p)
          LugarEncontrado(p)
        else if (sitios[id] case final Sitio s)
          ?index.lugarDeSitio(s),
    ];
  }

  @override
  Future<void> close() async {
    _sitios?.removeListener(_alLlegarSitios);
    _sitiosEstado?.removeListener(_alCambiarEstado);
    await _sub.cancel();
    return super.close();
  }
}
