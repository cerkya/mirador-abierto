import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../paraderos/geo.dart';
import '../paraderos/paraderos_cubit.dart';
import '../paraderos/paraderos_state.dart';
import '../paraderos/salidas_aviso.dart';
import '../paraderos/salidas_models.dart';
import '../paraderos/tictac.dart';
import '../ui/horario_tag.dart';
import '../ui/mirador_tokens.dart';
import 'hoy_copy.dart';
import 'hoy_widgets.dart';

const busSinSalidas =
    'No vemos buses programados desde aquí en la próxima hora y media.';

const _tabular = [FontFeature.tabularFigures()];

/// What Escuchar and the screen reader say for [bus], [minutos] away.
String busHablado(PrimerBus bus, int minutos) =>
    'Tu próximo bus pasa en ${minutesSpoken(minutos)}. Ruta ${bus.ruta} '
    'hacia ${bus.hacia}, desde ${bus.parada.nombre}.';

class BusBloque extends StatefulWidget {
  const BusBloque({required this.ahora, super.key});

  final DateTime Function() ahora;

  @override
  State<BusBloque> createState() => _BusBloqueState();
}

class _BusBloqueState extends State<BusBloque> {
  @override
  void initState() {
    super.initState();
    context.read<ParaderosCubit>().start();
  }

  @override
  Widget build(BuildContext context) {
    final ck = context.ck;
    final tokens = context.mirador;
    final cubit = context.read<ParaderosCubit>();
    return Tictac(
      onTick: cubit.refrescarSalidas,
      onResume: () => cubit.refrescarSalidas(alVolver: true),
      builder: (context) => BlocBuilder<ParaderosCubit, ParaderosState>(
        builder: (context, state) {
          final ya = widget.ahora();
          final bus = primerBus(state.results, state.salidas, ya);
          final minutos = bus == null ? null : minutosHasta(bus.hora, ya);
          return Column(
            key: const ValueKey('hoy-bus'),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Expanded(child: HoyEtiqueta('Tu próximo bus')),
                  if (bus != null) const HorarioTag(),
                ],
              ),
              hoyGap,
              if (bus == null || minutos == null)
                _SinBus(state: state)
              else ...[
                Semantics(
                  label: busHablado(bus, minutos),
                  excludeSemantics: true,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        crossAxisAlignment: WrapCrossAlignment.end,
                        spacing: 10,
                        children: [
                          Text(
                            '$minutos',
                            key: const ValueKey('hoy-bus-minutos'),
                            style: TextStyle(
                              fontSize: 74,
                              height: 1,
                              fontWeight: FontWeight.w600,
                              letterSpacing: -74 * 0.05,
                              fontFeatures: _tabular,
                              color: ck.textPrimary,
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Text(
                              'min',
                              style: TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w500,
                                color: ck.textPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 1,
                            ),
                            decoration: BoxDecoration(
                              color: tokens.routePill,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              bus.ruta,
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: tokens.onRoutePill,
                              ),
                            ),
                          ),
                          Text(
                            'hacia ${bus.hacia} · desde ${bus.parada.nombre}',
                            style: TextStyle(
                              fontSize: 16,
                              height: 1.35,
                              color: ck.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                hoyGap,
                Text(
                  salidasHorarioNote,
                  style: TextStyle(fontSize: 13, color: ck.textMuted),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _SinBus extends StatelessWidget {
  const _SinBus({required this.state});

  final ParaderosState state;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<ParaderosCubit>();
    return switch (state.status) {
      ParaderosStatus.loading || ParaderosStatus.locating => const SalidasAviso(
        status: SalidasStatus.loading,
      ),
      ParaderosStatus.offline => _conBoton(
        paraderosOfflineMessage,
        cubit.retry,
      ),
      ParaderosStatus.failure => _conBoton(
        paraderosFailureMessage,
        cubit.retry,
      ),
      ParaderosStatus.outOfCoverage => const HoyMensaje(
        paraderosOutOfCoverageMessage,
      ),
      ParaderosStatus.results => switch (state.salidasStatus) {
        SalidasStatus.ready ||
        null => _conBoton(busSinSalidas, cubit.retrySalidas),
        final aviso => SalidasAviso(status: aviso, onRetry: cubit.retrySalidas),
      },
      _ => _usarUbicacion(cubit),
    };
  }

  Widget _usarUbicacion(ParaderosCubit cubit) {
    final problema = ubicacionProblemaDe(state.why);
    final boton = problema == UbicacionProblema.denegadaSiempre
        ? CkButton(
            label: 'Abrir ajustes',
            icon: CkIcons.settings,
            fullWidth: true,
            onPressed: cubit.openSettings,
          )
        : CkButton(
            label: usarMiUbicacion,
            icon: CkIcons.myLocation,
            fullWidth: true,
            onPressed: cubit.useMyLocation,
          );
    if (problema == null) return boton;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [HoyMensaje(ubicacionMensaje(problema)), hoyGap, boton],
    );
  }

  Widget _conBoton(String mensaje, VoidCallback onPressed) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      HoyMensaje(mensaje),
      hoyGap,
      CkButton(
        label: salidasRetry,
        icon: CkIcons.refresh,
        variant: CkButtonVariant.secondary,
        fullWidth: true,
        onPressed: onPressed,
      ),
    ],
  );
}
