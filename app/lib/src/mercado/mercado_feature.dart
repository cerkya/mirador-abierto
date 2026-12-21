import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../compartir/mirador_link.dart';
import '../settings/municipio.dart';
import '../settings/settings_cubit.dart';
import '../shell/mirador_feature.dart';
import '../shell/tabs.dart';
import 'mercado_api.dart';
import 'mercado_cubit.dart';
import 'mercado_screen.dart';
import 'precios_widget.dart';
import 'sipsa_api.dart';
import 'sipsa_cubit.dart';

/// The Mercado tab: today's Corabastos prices in Bogotá, DANE SIPSA prices
/// in other towns.
class MercadoFeature extends MiradorFeature {
  /// Creates the feature from the Corabastos [api] and the [sipsa] prices;
  /// [municipios] finds the nearest market town, [now] dates the bulletin
  /// and [widget] gets each Corabastos bulletin for the home screen.
  MercadoFeature({
    required MercadoApi api,
    required SipsaApi sipsa,
    required MunicipiosCatalog municipios,
    DateTime Function() now = DateTime.now,
    PreciosWidget widget = const SinPreciosWidget(),
  }) : _mercado = MercadoCubit(api, now, widget: widget),
       _sipsa = SipsaCubit(sipsa, municipios);

  final MercadoCubit _mercado;
  final SipsaCubit _sipsa;

  @override
  MiradorTab get tab => MiradorTab.mercado;

  @override
  List<BlocProvider<dynamic>> providers() => [
    BlocProvider<MercadoCubit>.value(value: _mercado),
    BlocProvider<SipsaCubit>.value(value: _sipsa),
  ];

  @override
  Widget screen() => const MercadoScreen(key: ValueKey('screen-mercado'));

  @override
  String spoken(BuildContext context) {
    final municipio = context.read<SettingsCubit>().state.municipio;
    return municipio.codigo == Municipio.bogota.codigo
        ? context.read<MercadoCubit>().state.spoken
        : context.read<SipsaCubit>().state.spoken;
  }

  @override
  bool abrir(MiradorLink link) => link is PreciosLink;

  @override
  void dispose() {
    _mercado.close();
    _sipsa.close();
  }
}
