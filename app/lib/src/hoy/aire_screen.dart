import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../paraderos/geo.dart';
import '../ui/mirador_header.dart';
import 'aire_bars.dart';
import 'aire_cubit.dart';
import 'hoy_copy.dart';
import 'hoy_widgets.dart';

Future<void> abrirAire(BuildContext context) => Navigator.of(
  context,
).push(MaterialPageRoute<void>(builder: (_) => const AireScreen()));

List<Widget> aireSinResultado(AireState state, AireCubit cubit) {
  Widget reintentar(String label, VoidCallback onPressed) =>
      CkButton(label: label, fullWidth: true, onPressed: onPressed);
  return switch (state.status) {
    AireStatus.idle || AireStatus.result => [
      const HoyMensaje(aireAsk, icon: CkIcons.location, live: false),
      hoyGap,
      CkButton(
        label: 'Ver el aire cerca de ti',
        icon: CkIcons.explore,
        fullWidth: true,
        onPressed: cubit.check,
      ),
    ],
    AireStatus.locating => [const HoyMensaje('Buscando dónde estás…')],
    AireStatus.loading => [const HoyMensaje(aireLoadingMessage)],
    AireStatus.noStation => [
      const HoyMensaje(aireNoStationMessage),
      hoyGap,
      reintentar('Intentar otra vez', cubit.check),
    ],
    AireStatus.unavailable => [
      const HoyMensaje(aireUnavailableMessage),
      hoyGap,
      reintentar('Intentar otra vez', cubit.check),
    ],
    AireStatus.location => [
      HoyMensaje(
        ubicacionMensaje(state.problema ?? UbicacionProblema.sinSenal),
      ),
      hoyGap,
      if (state.problema == UbicacionProblema.denegadaSiempre)
        CkButton(
          label: 'Abrir ajustes',
          icon: CkIcons.settings,
          fullWidth: true,
          onPressed: cubit.openSettings,
        )
      else
        reintentar('Intentar otra vez', cubit.check),
    ],
  };
}

class AireScreen extends StatelessWidget {
  const AireScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<AireCubit>();
    return Scaffold(
      body: SafeArea(
        child: BlocBuilder<AireCubit, AireState>(
          builder: (context, state) {
            final cerca = state.status == AireStatus.result
                ? state.cerca
                : null;
            return ListView(
              key: const ValueKey('screen-aire'),
              padding: const EdgeInsets.fromLTRB(
                miradorGutter,
                4,
                miradorGutter,
                32,
              ),
              children: [
                const Align(
                  alignment: Alignment.centerLeft,
                  child: BackButton(),
                ),
                MiradorHeader(
                  title: 'Aire',
                  subtitle: cerca == null
                      ? null
                      : 'Estación ${cerca.estacion.nombre} · a '
                            '${distanceText(cerca.metros)}',
                ),
                const SizedBox(height: 16),
                if (cerca == null)
                  ...aireSinResultado(state, cubit)
                else ...[
                  AireLecturaVista(lecturas: cerca.lecturas),
                  hoyGap,
                  CkButton(
                    label: 'Volver a revisar',
                    variant: CkButtonVariant.secondary,
                    icon: CkIcons.refresh,
                    fullWidth: true,
                    onPressed: cubit.check,
                  ),
                ],
                const HoyFuente(aireSource),
              ],
            );
          },
        ),
      ),
    );
  }
}
