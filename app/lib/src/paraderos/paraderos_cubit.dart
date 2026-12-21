import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import 'buses_api.dart';
import 'buses_models.dart';
import 'device_location.dart';
import 'geo.dart';
import 'llegadas_api.dart';
import 'llegadas_models.dart';
import 'novedades_api.dart';
import 'novedades_models.dart';
import 'paradero.dart';
import 'paraderos_catalog.dart';
import 'paraderos_state.dart';
import 'salidas_api.dart';
import 'salidas_models.dart';
import 'ultima_parada.dart';

/// How many stops the list shows.
const paraderosShown = 5;

/// A position farther than this from every stop is outside the covered area.
const paraderosCoverageMeters = 5000.0;

/// How many of the nearest stops get their scheduled departures.
const salidasStops = 3;

/// How old the departures can be when the app comes back to the foreground
/// before they are asked again.
const salidasVigencia = Duration(minutes: 5);

/// How long a stop's service news are shown again without asking, the age
/// the server keeps them.
const novedadesVigencia = Duration(seconds: 60);

class ParaderosCubit extends Cubit<ParaderosState> {
  ParaderosCubit(
    this._catalog,
    this._location, {
    this.salidas,
    this.llegadas,
    this.novedades,
    this.buses,
    DateTime Function()? now,
    this.ultima,
  }) : now = now ?? DateTime.now,
       super(const ParaderosState());

  final ParaderosCatalog _catalog;
  final DeviceLocation _location;
  final SalidasApi? salidas;

  /// Where the nearest stop's live arrivals come from, or null for none.
  final LlegadasApi? llegadas;

  /// Where the nearest stop's service news come from, or null for none.
  final NovedadesApi? novedades;

  /// Where the map of a route's buses comes from, or null for none.
  final BusesApi? buses;

  /// Where the last nearest or chosen stop is kept.
  final UltimaParadaStore? ultima;

  /// The clock the departures are compared with.
  final DateTime Function() now;
  ParaderosIndex? _index;

  /// The stops file once [ensureLoaded] has read it, or null.
  ParaderosIndex? get index => _index;
  Future<void>? _loading;
  bool _loaded = false;
  Future<void>? _starting;
  DateTime? _respondidas;
  bool _conBuses = false;
  Timer? _enVivoTimer;
  bool _enVivoVisible = false;
  List<ParaderoCerca>? _enVivoPidiendo;
  String? _novedadesPidiendo;
  NovedadesParada? _novedadesUltimas;
  DateTime? _novedadesVence;
  BusesRuta? _busesPidiendo;

  /// Opens the stops file the first time the Moverme tab is shown. It never
  /// touches the location.
  Future<void> ensureLoaded() =>
      _loading ?? (_loaded ? Future.value() : load());

  Future<void> load() => _loading ??= _load().whenComplete(() {
    _loading = null;
    _loaded = true;
  });

  Future<void> retry() => load();

  /// Shows the stops when the app opens: the saved stop at once, then the
  /// nearest ones when the location permission was already given. It never
  /// asks for the permission, and only stop codes leave the phone.
  Future<void> start() => _starting ??= _start();

  Future<void> _start() async {
    await ensureLoaded();
    final index = _index;
    if (isClosed || index == null || state.status != ParaderosStatus.idle) {
      return;
    }
    final codigo = ultima?.codigo;
    final guardada = codigo == null
        ? null
        : index.paraderos.where((p) => p.id == codigo).firstOrNull;
    if (guardada != null) {
      _show(index, guardada.punto, label: guardada.nombre);
    }
    final antes = state;
    if (!await _permitida() || !_sinCambios(antes)) return;
    if (guardada == null) {
      emit(const ParaderosState(status: ParaderosStatus.locating));
    }
    final esperado = state;
    final position = await _silentPosition();
    if (!_sinCambios(esperado)) return;
    if (position != null) {
      _show(index, position);
    } else if (guardada == null) {
      emit(const ParaderosState());
    }
  }

  bool _sinCambios(ParaderosState antes) =>
      !isClosed &&
      state.status == antes.status &&
      identical(state.results, antes.results);

  Future<bool> _permitida() async {
    try {
      return await _location.check() == LocationAccess.granted;
    } on Object {
      return false;
    }
  }

  Future<GeoPoint?> _silentPosition() async {
    try {
      return await _location.current();
    } on Object {
      return null;
    }
  }

  /// Asks again for the departures of the stops shown, unless a request for
  /// them is still out.
  Future<void> retrySalidas() async {
    if (state.status != ParaderosStatus.results ||
        state.salidasStatus == SalidasStatus.loading) {
      return;
    }
    await _loadSalidas(state.results);
  }

  /// Keeps the departures current: asks again when the app comes back to the
  /// foreground ([alVolver]) and the last answer is older than
  /// [salidasVigencia], or when every bus the last answer had has gone.
  Future<void> refrescarSalidas({bool alVolver = false}) async {
    if (state.status != ParaderosStatus.results) return;
    final ya = now();
    final respondidas = _respondidas;
    final vieja =
        alVolver &&
        (respondidas == null || ya.difference(respondidas) >= salidasVigencia);
    final agotadas =
        _conBuses && proximosBuses(state.results, state.salidas, ya).isEmpty;
    if (vieja || agotadas) await retrySalidas();
  }

  Future<void> _load() async {
    _index = await _catalog.stored();
    if (isClosed) return;
    if (_index == null) {
      emit(const ParaderosState(status: ParaderosStatus.loading));
    }
    final refresh = await _catalog.refresh();
    if (isClosed) return;
    switch (refresh) {
      case ParaderosUpdated(:final index):
        _index = index;
      case ParaderosUnreachable() when _index == null:
        emit(const ParaderosState(status: ParaderosStatus.offline));
        return;
      case ParaderosFailed() || ParaderosUnchanged() || ParaderosSkipped()
          when _index == null:
        emit(const ParaderosState(status: ParaderosStatus.failure));
        return;
      default:
    }
    if (state.status == ParaderosStatus.loading) {
      emit(const ParaderosState());
    }
  }

  /// The person tapped "Usar mi ubicación": the one place location is asked.
  Future<void> useMyLocation() async {
    await ensureLoaded();
    final index = _index;
    if (index == null || state.status == ParaderosStatus.locating) return;
    emit(const ParaderosState(status: ParaderosStatus.locating));
    final access = await _location.request();
    if (isClosed) return;
    switch (access) {
      case LocationAccess.denied:
        _typing(TypingWhy.denied);
      case LocationAccess.deniedForever:
        _typing(TypingWhy.deniedForever);
      case LocationAccess.serviceOff:
        _typing(TypingWhy.serviceOff);
      case LocationAccess.granted:
        final position = await _location.current();
        if (isClosed) return;
        if (position == null) {
          _typing(TypingWhy.noFix);
        } else {
          _show(index, position);
        }
    }
  }

  void chooseTyping() => _typing(TypingWhy.chosen);

  Future<void> openSettings() => _location.openSettings();

  Future<void> searchPlace(String raw) async {
    final index = _index;
    final query = raw.trim();
    if (index == null || query.isEmpty) return;
    final found = index.searchStations(query);
    if (found.isEmpty) {
      emit(ParaderosState(status: ParaderosStatus.noMatch, query: query));
    } else if (found.length == 1) {
      await pickStation(found.first);
    } else {
      emit(
        ParaderosState(
          status: ParaderosStatus.matches,
          query: query,
          matches: found,
        ),
      );
    }
  }

  Future<void> pickStation(Paradero station) async {
    final index = _index;
    if (index == null) return;
    _show(index, station.punto, label: station.nombre, excludeId: station.id);
  }

  void reset() => emit(const ParaderosState());

  /// The screen is in view and the app in the foreground: asks for the
  /// nearest stop's live arrivals now and every [llegadasCada]. Only that
  /// stop's id leaves the phone.
  void verEnVivo() {
    if (_enVivoVisible) return;
    _enVivoVisible = true;
    _arrancarEnVivo();
  }

  /// The screen left the view or the app went to the background: stops
  /// asking and forgets the live answer, so the timetable shows again.
  void pausarEnVivo() {
    _enVivoVisible = false;
    _pararEnVivo();
    if (!isClosed && state.enVivo != null) emit(state.withEnVivo(null));
  }

  void _pararEnVivo() {
    _enVivoTimer?.cancel();
    _enVivoTimer = null;
  }

  void _arrancarEnVivo() {
    _pararEnVivo();
    if (!_enVivoVisible ||
        llegadas == null ||
        isClosed ||
        state.status != ParaderosStatus.results) {
      return;
    }
    _cargarVivos();
    _enVivoTimer = Timer.periodic(llegadasCada, (_) => _cargarVivos());
  }

  void _cargarVivos() {
    unawaited(_cargarEnVivo());
    unawaited(_cargarBuses());
  }

  /// The person tapped «Ver dónde va» on [ruta]: opens the map of that
  /// route's buses heading to the nearest stop, asked now and then with the
  /// live arrivals while the screen is in view. Only the stop's id and the
  /// route code leave the phone.
  void verBuses(String ruta) {
    final cerca = state.results.firstOrNull;
    if (buses == null ||
        isClosed ||
        state.status != ParaderosStatus.results ||
        cerca == null) {
      return;
    }
    final abierto = state.busesCerca;
    if (abierto != null && abierto.ruta == ruta) return;
    emit(
      state.withBuses(
        BusesRuta(cerca.paradero.id, ruta, BusesEstado.cargando, const []),
      ),
    );
    unawaited(_cargarBuses());
  }

  /// Closes the map of a route's buses.
  void ocultarBuses() {
    if (!isClosed && state.buses != null) emit(state.withBuses(null));
  }

  Future<void> _cargarBuses() async {
    final api = buses;
    final pedido = state.busesCerca;
    if (api == null || pedido == null || !_enVivoVisible || isClosed) return;
    if (_busesPidiendo?.paraderoId == pedido.paraderoId &&
        _busesPidiendo?.ruta == pedido.ruta) {
      return;
    }
    _busesPidiendo = pedido;
    BusesRuta answer;
    try {
      answer = BusesRuta(
        pedido.paraderoId,
        pedido.ruta,
        BusesEstado.listo,
        await api.fetch(pedido.paraderoId, pedido.ruta),
      );
    } on Object {
      answer = BusesRuta(
        pedido.paraderoId,
        pedido.ruta,
        BusesEstado.falla,
        const [],
      );
    }
    if (identical(_busesPidiendo, pedido)) _busesPidiendo = null;
    final abierto = state.busesCerca;
    if (isClosed ||
        abierto == null ||
        abierto.paraderoId != pedido.paraderoId ||
        abierto.ruta != pedido.ruta) {
      return;
    }
    emit(state.withBuses(answer));
  }

  Future<void> _cargarEnVivo() async {
    final api = llegadas;
    final results = state.results;
    if (api == null ||
        isClosed ||
        state.status != ParaderosStatus.results ||
        results.isEmpty) {
      _pararEnVivo();
      return;
    }
    if (identical(_enVivoPidiendo, results)) return;
    _enVivoPidiendo = results;
    final id = results.first.paradero.id;
    List<Llegada> answer;
    try {
      answer = await api.fetch(id);
    } on Object {
      answer = const [];
    }
    if (identical(_enVivoPidiendo, results)) _enVivoPidiendo = null;
    if (!_showing(results) || !_enVivoVisible) return;
    emit(state.withEnVivo(answer.isEmpty ? null : LlegadasParada(id, answer)));
  }

  @override
  Future<void> close() {
    _pararEnVivo();
    return super.close();
  }

  void _typing(TypingWhy why) =>
      emit(ParaderosState(status: ParaderosStatus.typing, why: why));

  void _show(
    ParaderosIndex index,
    GeoPoint origin, {
    String? label,
    String? excludeId,
  }) {
    final near = index.nearest(
      origin,
      count: paraderosShown,
      excludeId: excludeId,
    );
    if (near.isEmpty || near.first.metros > paraderosCoverageMeters) {
      emit(const ParaderosState(status: ParaderosStatus.outOfCoverage));
      return;
    }
    emit(
      ParaderosState(
        status: ParaderosStatus.results,
        results: near,
        originLabel: label,
        origin: origin,
      ),
    );
    unawaited(ultima?.guardar(excludeId ?? near.first.paradero.id));
    unawaited(_loadSalidas(state.results));
    _arrancarEnVivo();
    _verNovedades(near.first.paradero.id);
  }

  void _verNovedades(String id) {
    final api = novedades;
    if (api == null) return;
    final ultimas = _novedadesUltimas;
    final vence = _novedadesVence;
    if (ultimas?.paraderoId == id && vence != null && now().isBefore(vence)) {
      emit(state.withNovedades(ultimas));
      return;
    }
    if (_novedadesPidiendo == id) return;
    _novedadesPidiendo = id;
    unawaited(_cargarNovedades(api, id));
  }

  Future<void> _cargarNovedades(NovedadesApi api, String id) async {
    List<Novedad> answer;
    try {
      answer = await api.fetch(id);
    } on Object {
      answer = const [];
    }
    if (_novedadesPidiendo == id) _novedadesPidiendo = null;
    if (isClosed ||
        state.status != ParaderosStatus.results ||
        state.results.firstOrNull?.paradero.id != id) {
      return;
    }
    final parada = NovedadesParada(id, answer);
    _novedadesUltimas = parada;
    _novedadesVence = now().add(novedadesVigencia);
    emit(state.withNovedades(parada));
  }

  Future<void> _loadSalidas(List<ParaderoCerca> results) async {
    final api = salidas;
    if (api == null) return;
    final ids = [for (final r in results.take(salidasStops)) r.paradero.id];
    emit(
      state.withSalidas({
        for (final id in ids) id: const SalidasParada(SalidasStatus.loading),
      }),
    );
    await Future.wait([
      for (final id in ids)
        () async {
          SalidasParada answer;
          try {
            answer = SalidasParada(SalidasStatus.ready, await api.fetch(id));
          } on SalidasOffline {
            answer = const SalidasParada(SalidasStatus.offline);
          } on SalidasUnavailable {
            answer = const SalidasParada(SalidasStatus.unavailable);
          }
          if (!_showing(results)) return;
          emit(state.withSalidas({...state.salidas, id: answer}));
        }(),
    ]);
    if (!_showing(results)) return;
    _respondidas = now();
    _conBuses = proximosBuses(results, state.salidas, _respondidas!).isNotEmpty;
  }

  bool _showing(List<ParaderoCerca> results) =>
      !isClosed &&
      state.status == ParaderosStatus.results &&
      identical(state.results, results);
}
