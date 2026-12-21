import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../mercado/mercado_cubit.dart';
import '../quejas/dias_habiles.dart';
import '../quejas/mis_quejas_cubit.dart';
import '../rutas/donde_vas.dart';
import '../settings/movilidad_screen.dart';
import '../settings/municipio_cercano.dart';
import '../settings/settings.dart';
import '../settings/settings_cubit.dart';
import '../ui/mirador_header.dart';
import '../ui/mirador_tokens.dart';
import 'dinero_cubit.dart';
import 'hoy_aire.dart';
import 'hoy_bus.dart';
import 'hoy_copy.dart';
import 'hoy_dinero.dart';
import 'hoy_filas.dart';
import 'hoy_municipio.dart';
import 'hoy_pico.dart';
import 'hoy_wifi.dart';
import 'lo_de_hoy.dart';
import 'pico_y_placa_cubit.dart';
import 'wifi_cubit.dart';

const hoyElegirModos = 'Elegir cómo te mueves';

class HoyScreen extends StatefulWidget {
  const HoyScreen({this.now, super.key});

  final DateTime Function()? now;

  @override
  State<HoyScreen> createState() => _HoyScreenState();
}

class _HoyScreenState extends State<HoyScreen> {
  DateTime _ahora() => (widget.now ?? DateTime.now)();

  @override
  void initState() {
    super.initState();
    context.read<WifiCubit>().ensureLoaded();
    context.read<DineroCubit>().ensureLoaded();
    context.read<PicoYPlacaCubit>().ensureLoaded(
      municipio: context.read<SettingsCubit>().state.municipio,
    );
    context.read<MercadoCubit>().loadOnce();
    context.read<MunicipioCercanoCubit>().revisar();
  }

  @override
  Widget build(BuildContext context) {
    final hoy = context.watch<MisQuejasCubit>().state.hoy;
    final modos = context.select<SettingsCubit, Set<Movilidad>>(
      (c) => c.state.movilidad ?? const {},
    );
    final fecha = fechaEnPalabras(hoy).replaceFirst(' de ${hoy.year}', '');
    final conBus = modos.contains(Movilidad.bus);
    final conTuLlave =
        conBus &&
        _tuLlave.contains(
          context.select<SettingsCubit, String>(
            (c) => c.state.municipio.codigo,
          ),
        );
    final conPico =
        modos.contains(Movilidad.carro) || modos.contains(Movilidad.moto);
    final conAire =
        modos.contains(Movilidad.bici) || modos.contains(Movilidad.pie);
    final aireGrande = conAire && !conBus;
    const separacion = SizedBox(height: 28);
    final lista = ListView(
      key: const ValueKey('screen-hoy'),
      padding: const EdgeInsets.fromLTRB(miradorGutter, 8, miradorGutter, 24),
      children: [
        Align(
          alignment: Alignment.centerRight,
          child: _ModosChip(modos: modos),
        ),
        const SizedBox(height: 8),
        MiradorHeader(
          title: hoyTitle,
          subtitle: fecha[0].toUpperCase() + fecha.substring(1),
        ),
        separacion,
        const MunicipioSugerencia(espacio: separacion),
        if (conBus) ...[
          BusBloque(ahora: _ahora),
          const DondeVasHoy(),
          separacion,
        ],
        if (conPico) ...[PicoBloque(modos: modos, ahora: _ahora), separacion],
        if (aireGrande) ...[
          AireGrande(
            encabezado: modos.contains(Movilidad.bici)
                ? aireLeadBici
                : aireLeadPie,
          ),
          separacion,
        ],
        DecoratedBox(
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: context.mirador.hairline)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (conTuLlave) const TuLlaveFila(),
              if (!aireGrande) const AireFila(),
              const MercadoFila(),
              const QuejaFila(),
              const WifiBloque(),
            ],
          ),
        ),
        separacion,
        DineroBloque(ahora: _ahora),
        separacion,
        const LoDeHoyCard(),
      ],
    );
    return BlocListener<SettingsCubit, SettingsState>(
      listenWhen: (antes, ahora) =>
          antes.municipio.codigo != ahora.municipio.codigo,
      listener: (context, settings) => context
          .read<PicoYPlacaCubit>()
          .ensureLoaded(municipio: settings.municipio),
      child: lista,
    );
  }
}

class _ModosChip extends StatelessWidget {
  const _ModosChip({required this.modos});

  final Set<Movilidad> modos;

  @override
  Widget build(BuildContext context) {
    final tokens = context.mirador;
    final nombres = [
      for (final m in Movilidad.values)
        if (modos.contains(m)) m.corto,
    ];
    final etiqueta = nombres.isEmpty ? hoyElegirModos : nombres.join(' · ');
    return Semantics(
      button: true,
      label: nombres.isEmpty
          ? hoyElegirModos
          : 'Cómo te mueves: $etiqueta. Cambiar',
      excludeSemantics: true,
      onTap: () => abrirMovilidad(context),
      child: GestureDetector(
        key: const ValueKey('hoy-modos'),
        behavior: HitTestBehavior.opaque,
        onTap: () => abrirMovilidad(context),
        child: Container(
          constraints: const BoxConstraints(minHeight: 44),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(MiradorTokens.pillRadius),
            border: Border.all(color: tokens.hairline),
          ),
          child: Align(
            widthFactor: 1,
            child: Text(
              etiqueta,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: context.ck.textPrimary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

const _tuLlave = {'11001', '25754'};
