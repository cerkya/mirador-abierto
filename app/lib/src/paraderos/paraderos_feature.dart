import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_map/flutter_map.dart';

import '../lugares/sitio.dart';
import '../rutas/recientes_store.dart';
import '../rutas/rutas_api.dart';
import '../rutas/rutas_cubit.dart';
import '../shell/mirador_feature.dart';
import '../shell/tabs.dart';
import 'buses_api.dart';
import 'device_location.dart';
import 'llegadas_api.dart';
import 'novedades_api.dart';
import 'paraderos_catalog.dart';
import 'paraderos_cubit.dart';
import 'paraderos_screen.dart';
import 'salidas_api.dart';
import 'ultima_parada.dart';

/// The Moverme tab: the nearest stops.
class ParaderosFeature extends MiradorFeature {
  /// Creates the feature from the stop [catalog] and the phone [location]. With
  /// [salidas] the nearest stops also show their scheduled departures, and
  /// with [llegadas] the nearest one shows its live arrivals, with
  /// [novedades] its service news, with [buses] a map of a live route's
  /// buses, and
  /// with [rutas] the «¿A dónde vas?» planner opens, keeping its last
  /// destinations in [recientes]. The planner lists places from [sitios]
  /// and words its search copy by [sitiosEstado].
  ParaderosFeature({
    required ParaderosCatalog catalog,
    required DeviceLocation location,
    SalidasApi? salidas,
    LlegadasApi? llegadas,
    NovedadesApi? novedades,
    BusesApi? buses,
    DateTime Function()? now,
    UltimaParadaStore? ultima,
    RutasApi? rutas,
    RecientesRutasStore? recientes,
    ValueListenable<SitiosIndex?>? sitios,
    ValueListenable<SitiosEstado>? sitiosEstado,
    VoidCallback? reintentarSitios,
    this.tileProvider,
  }) : _paraderos = ParaderosCubit(
         catalog,
         location,
         salidas: salidas,
         llegadas: llegadas,
         novedades: novedades,
         buses: buses,
         now: now,
         ultima: ultima,
       ) {
    _rutas = RutasCubit(
      paraderos: _paraderos,
      api: rutas,
      recientes: recientes,
      sitios: sitios,
      sitiosEstado: sitiosEstado,
      reintentarSitios: reintentarSitios,
      now: now,
    );
  }

  final TileProvider? tileProvider;
  final ParaderosCubit _paraderos;
  late final RutasCubit _rutas;

  @override
  MiradorTab get tab => MiradorTab.moverme;

  @override
  List<BlocProvider<dynamic>> providers() => [
    BlocProvider<ParaderosCubit>.value(value: _paraderos),
    BlocProvider<RutasCubit>.value(value: _rutas),
  ];

  @override
  Widget screen() => ParaderosScreen(tileProvider: tileProvider);

  @override
  String spoken(BuildContext context) =>
      context.read<ParaderosCubit>().state.spoken;

  @override
  void dispose() {
    _rutas.close();
    _paraderos.close();
  }
}
