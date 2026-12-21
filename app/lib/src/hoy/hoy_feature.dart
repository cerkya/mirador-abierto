import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../paraderos/device_location.dart';
import '../paraderos/paraderos_cubit.dart';
import '../paraderos/salidas_models.dart';
import '../settings/settings.dart';
import '../settings/settings_cubit.dart';
import '../shell/mirador_feature.dart';
import '../shell/tabs.dart';
import 'aire_cubit.dart';
import 'dinero.dart';
import 'dinero_cubit.dart';
import 'hoy_apis.dart';
import 'hoy_bus.dart';
import 'hoy_screen.dart';
import 'pico_y_placa_cubit.dart';
import 'pico_y_placa_store.dart';
import 'stored_catalog.dart';
import 'wifi.dart';
import 'wifi_cubit.dart';

/// The Hoy tab: the air, free wifi, pico y placa and money for today.
class HoyFeature extends MiradorFeature {
  /// Creates the feature from its data sources and the phone [location].
  HoyFeature({
    required AireApi aire,
    required Catalog<WifiIndex> wifi,
    required PicoYPlacaApi picoYPlaca,
    required DeviceLocation location,
    required PicoYPlacaStore store,
    required Catalog<Dinero> dinero,
    DateTime Function()? now,
  }) : _now = now,
       _aire = AireCubit(aire, location),
       _wifi = WifiCubit(wifi, location),
       _pico = PicoYPlacaCubit(picoYPlaca, store, now: now),
       _dinero = DineroCubit(dinero);

  final DateTime Function()? _now;
  final AireCubit _aire;
  final WifiCubit _wifi;
  final PicoYPlacaCubit _pico;
  final DineroCubit _dinero;

  @override
  MiradorTab get tab => MiradorTab.hoy;

  @override
  List<BlocProvider<dynamic>> providers() => [
    BlocProvider<AireCubit>.value(value: _aire),
    BlocProvider<WifiCubit>.value(value: _wifi),
    BlocProvider<PicoYPlacaCubit>.value(value: _pico),
    BlocProvider<DineroCubit>.value(value: _dinero),
  ];

  @override
  Widget screen() => HoyScreen(now: _now);

  @override
  String spoken(BuildContext context) {
    final modos =
        context.read<SettingsCubit>().state.movilidad ?? const <Movilidad>{};
    final conPico =
        modos.contains(Movilidad.carro) || modos.contains(Movilidad.moto);
    final ahora = (_now ?? DateTime.now)();
    final paraderos = context.read<ParaderosCubit>().state;
    final bus = modos.contains(Movilidad.bus)
        ? primerBus(paraderos.results, paraderos.salidas, ahora)
        : null;
    return [
      'Hoy.',
      if (bus != null) busHablado(bus, minutosHasta(bus.hora, ahora)),
      context.read<AireCubit>().state.spoken,
      context.read<WifiCubit>().state.spoken,
      if (conPico) context.read<PicoYPlacaCubit>().state.spoken,
      context.read<DineroCubit>().state.spoken(ahora),
    ].join(' ');
  }

  @override
  void dispose() {
    _aire.close();
    _wifi.close();
    _pico.close();
    _dinero.close();
  }
}
