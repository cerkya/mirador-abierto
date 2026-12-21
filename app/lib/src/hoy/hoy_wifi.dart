import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../paraderos/geo.dart';
import '../ui/mirador_tokens.dart';
import 'hoy_copy.dart';
import 'hoy_widgets.dart';
import 'wifi_cubit.dart';

class WifiBloque extends StatelessWidget {
  const WifiBloque({super.key});

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<WifiCubit>();
    return BlocBuilder<WifiCubit, WifiState>(
      builder: (context, state) => Column(
        key: const ValueKey('hoy-wifi'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          HoyFila(
            titulo: 'WiFi gratis',
            detalle: 'Zonas públicas cerca',
            trailing: switch (state.status) {
              WifiStatus.results => HoyValor(
                'A ${distanceText(state.results.first.metros)}',
              ),
              WifiStatus.idle => HoyValor(
                wifiBuscar,
                color: context.mirador.link,
              ),
              _ => null,
            },
            onTap: state.status == WifiStatus.idle ? cubit.useMyLocation : null,
          ),
          hoyGap,
          ...switch (state.status) {
            WifiStatus.idle => [const HoyFuente(wifiAsk)],
            WifiStatus.loading => [const HoyMensaje(wifiLoadingMessage)],
            WifiStatus.offline => [
              const HoyMensaje(wifiOfflineMessage),
              hoyGap,
              CkButton(
                label: 'Intentar otra vez',
                fullWidth: true,
                onPressed: cubit.retry,
              ),
            ],
            WifiStatus.failure => [
              const HoyMensaje(wifiFailureMessage),
              hoyGap,
              CkButton(
                label: 'Intentar otra vez',
                fullWidth: true,
                onPressed: cubit.retry,
              ),
            ],
            WifiStatus.locating => [const HoyMensaje('Buscando dónde estás…')],
            WifiStatus.results => _results(context, state, cubit),
            WifiStatus.none => [
              const HoyMensaje(wifiNoneMessage),
              hoyGap,
              CkButton(
                label: 'Buscar otra vez',
                fullWidth: true,
                onPressed: cubit.useMyLocation,
              ),
            ],
            WifiStatus.location => [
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
                CkButton(
                  label: 'Intentar otra vez',
                  fullWidth: true,
                  onPressed: cubit.useMyLocation,
                ),
            ],
          },
          HoyFuente(
            wifiFuenteDe(
              state.status == WifiStatus.results ? state.results : const [],
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _results(
    BuildContext context,
    WifiState state,
    WifiCubit cubit,
  ) {
    final text = Theme.of(context).textTheme;
    return [
      Semantics(
        liveRegion: true,
        child: Text('Las más cercanas primero', style: text.bodyLarge),
      ),
      hoyGap,
      for (final cerca in state.results) ...[
        Semantics(
          label: [
            cerca.punto.nombre,
            ?cerca.punto.direccion,
            distanceSpoken(cerca.metros),
          ].join(', '),
          excludeSemantics: true,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(CkIcons.wifi, color: context.mirador.link),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      cerca.punto.nombre,
                      style: text.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (cerca.punto.direccion != null)
                      Text(cerca.punto.direccion!, style: text.bodyMedium),
                    Text(
                      'A ${distanceText(cerca.metros)}',
                      style: text.bodyMedium?.copyWith(
                        color: context.ck.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        hoyGap,
      ],
      Text(
        wifiStraightLine,
        style: text.bodyMedium?.copyWith(color: context.ck.textSecondary),
      ),
      hoyGap,
      CkButton(
        label: 'Usar mi ubicación otra vez',
        variant: CkButtonVariant.secondary,
        icon: CkIcons.myLocation,
        fullWidth: true,
        onPressed: cubit.useMyLocation,
      ),
    ];
  }
}
