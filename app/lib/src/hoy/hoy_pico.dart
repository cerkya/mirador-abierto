import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../empresas/revisar_screen.dart' show UrlOpener;
import '../settings/settings.dart';
import '../ui/mirador_tokens.dart';
import 'hoy_copy.dart';
import 'hoy_widgets.dart';
import 'pico_y_placa.dart';
import 'pico_y_placa_cubit.dart';

List<Vehiculo> vehiculosDe(Set<Movilidad> modos) => [
  if (modos.contains(Movilidad.carro)) ...[Vehiculo.particular, Vehiculo.taxi],
  if (modos.contains(Movilidad.moto)) Vehiculo.moto,
];

double _fraccion(String hhmm) {
  final partes = hhmm.split(':');
  return (int.parse(partes[0]) * 60 + int.parse(partes[1])) / 1440;
}

String _hhmm(DateTime ahora) {
  final local = ahora.toUtc().subtract(const Duration(hours: 5));
  return '${local.hour.toString().padLeft(2, '0')}:'
      '${local.minute.toString().padLeft(2, '0')}';
}

class PicoBloque extends StatefulWidget {
  const PicoBloque({required this.modos, required this.ahora, super.key});

  final Set<Movilidad> modos;
  final DateTime Function() ahora;

  @override
  State<PicoBloque> createState() => _PicoBloqueState();
}

class _PicoBloqueState extends State<PicoBloque> {
  void _asegurarVehiculo(PicoYPlacaState state, List<Vehiculo> permitidos) {
    if (permitidos.isEmpty || permitidos.contains(state.vehiculo)) return;
    final cubit = context.read<PicoYPlacaCubit>();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || cubit.isClosed) return;
      if (permitidos.contains(cubit.state.vehiculo)) return;
      cubit.chooseVehiculo(permitidos.first);
    });
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<PicoYPlacaCubit>();
    final permitidos = vehiculosDe(widget.modos);
    return BlocBuilder<PicoYPlacaCubit, PicoYPlacaState>(
      builder: (context, state) {
        _asegurarVehiculo(state, permitidos);
        final tokens = context.mirador;
        final ck = context.ck;
        final resultado = state.resultado;
        final respuesta = state.respuesta;
        final pendiente = respuesta == null ? state.pendiente : null;
        final ahora = widget.ahora();
        final (veredicto, tono) = switch (resultado) {
          PicoYPlacaRestringido(otrasFranjas: [_, ...]) => (
            'Hoy tienes pico y placa',
            tokens.statusRed,
          ),
          PicoYPlacaRestringido() => ('Hoy no puedes salir', tokens.statusRed),
          PicoYPlacaLibre() => ('Hoy puedes salir', tokens.statusGreen),
          _ => (null, tokens.statusAmber),
        };
        final pide = state.pide;
        final primero = pide == DigitoPlaca.primero;
        final elegido = primero ? state.primerDigito : state.digito;
        final aviso =
            resultado is PicoYPlacaNoSePudo ||
            resultado is PicoYPlacaVencida ||
            resultado is PicoYPlacaSinReglas;
        return Column(
          key: const ValueKey('hoy-pico'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            HoyEtiqueta(state.titulo),
            hoyGap,
            Semantics(
              liveRegion: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (veredicto != null)
                    Text(
                      veredicto,
                      style: TextStyle(
                        fontSize: 35,
                        height: 1.1,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -35 * 0.03,
                        color: tono,
                      ),
                    ),
                  if (aviso && respuesta != null)
                    Text(
                      respuesta,
                      style: TextStyle(
                        fontSize: 22,
                        height: 1.25,
                        fontWeight: FontWeight.w700,
                        color: tono,
                      ),
                    ),
                  if (respuesta != null && !aviso)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        respuesta,
                        style: TextStyle(
                          fontSize: 16,
                          height: 1.35,
                          color: ck.textSecondary,
                        ),
                      ),
                    ),
                  if (pendiente != null) HoyMensaje(pendiente, live: false),
                ],
              ),
            ),
            hoyGap,
            _Banda(resultado: resultado, hhmm: _hhmm(ahora)),
            if (permitidos.length > 1) ...[
              hoyGap,
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final v in permitidos)
                    _Pastilla(
                      label: v.label,
                      selected: state.vehiculo == v,
                      onTap: () => cubit.chooseVehiculo(v),
                    ),
                ],
              ),
            ],
            if (pide != null) ...[
              hoyGap,
              Text(
                primero ? picoFirstDigitLabel : picoDigitLabel,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: ck.textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              for (final fila in const [
                [1, 2, 3, 4, 5],
                [6, 7, 8, 9, 0],
              ]) ...[
                Row(
                  children: [
                    for (var i = 0; i < fila.length; i++) ...[
                      if (i > 0) const SizedBox(width: 8),
                      Expanded(
                        child: _Pastilla(
                          key: ValueKey(
                            primero
                                ? 'pico-primer-digito-${fila[i]}'
                                : 'pico-digito-${fila[i]}',
                          ),
                          label: '${fila[i]}',
                          selected: elegido == fila[i],
                          onTap: () => primero
                              ? cubit.setPrimerDigito('${fila[i]}')
                              : cubit.setDigito('${fila[i]}'),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 8),
              ],
              Text(
                picoPrivacy,
                style: TextStyle(fontSize: 13, color: ck.textMuted),
              ),
            ],
            if (state.vigenteDesdeTexto != null) ...[
              hoyGap,
              Text(
                state.vigenteDesdeTexto!,
                style: TextStyle(fontSize: 15, color: ck.textPrimary),
              ),
            ],
            if (state.fuenteNombre != null)
              Text(
                state.fuenteNombre!,
                style: TextStyle(fontSize: 14, color: ck.textSecondary),
              ),
            if (state.fuenteUrl != null)
              CkButton(
                label: 'Ver el decreto',
                icon: CkIcons.openInNew,
                variant: CkButtonVariant.ghost,
                fullWidth: true,
                onPressed: () =>
                    context.read<UrlOpener>()(Uri.parse(state.fuenteUrl!)),
              ),
          ],
        );
      },
    );
  }
}

class _Banda extends StatelessWidget {
  const _Banda({required this.resultado, required this.hhmm});

  final PicoYPlacaResultado? resultado;
  final String hhmm;

  @override
  Widget build(BuildContext context) {
    final tokens = context.mirador;
    final ck = context.ck;
    final r = resultado;
    final ahora = _fraccion(hhmm);
    final label = switch (r) {
      final PicoYPlacaRestringido r =>
        'Restricción ${picoFranjasTexto([for (final f in r.franjas) (horaCorta(f.desde), horaCorta(f.hasta))])}; '
            'ahora son las ${horaCorta(hhmm)}',
      PicoYPlacaLibre() =>
        'Sin restricción hoy; ahora son las ${horaCorta(hhmm)}',
      _ => 'Restricción no disponible; ahora son las ${horaCorta(hhmm)}',
    };
    final estilo = TextStyle(fontSize: 12, color: ck.textMuted);
    return Semantics(
      key: const ValueKey('pico-banda'),
      container: true,
      label: label,
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(
            builder: (context, caja) {
              final ancho = caja.maxWidth;
              return SizedBox(
                height: 30,
                child: Stack(
                  children: [
                    Positioned(
                      left: 0,
                      right: 0,
                      top: 8,
                      height: 14,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: tokens.soft,
                          borderRadius: BorderRadius.circular(7),
                        ),
                      ),
                    ),
                    if (r is PicoYPlacaRestringido)
                      for (final f in r.franjas)
                        Positioned(
                          key: ValueKey('pico-franja-${f.desde}'),
                          left: _fraccion(f.desde) * ancho,
                          width:
                              (_fraccion(f.hasta) - _fraccion(f.desde)) * ancho,
                          top: 8,
                          height: 14,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: tokens.statusRed,
                              borderRadius: BorderRadius.circular(7),
                            ),
                          ),
                        ),
                    Positioned(
                      left: ahora * ancho - 1,
                      top: 0,
                      width: 2,
                      height: 30,
                      child: ColoredBox(color: ck.textPrimary),
                    ),
                  ],
                ),
              );
            },
          ),
          Align(
            alignment: Alignment(ahora * 2 - 1, 0),
            child: Text(
              'ahora',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: ck.textPrimary,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('0:00', style: estilo),
              Text('12:00', style: estilo),
              Text('24:00', style: estilo),
            ],
          ),
        ],
      ),
    );
  }
}

class _Pastilla extends StatelessWidget {
  const _Pastilla({
    required this.label,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.mirador;
    final ck = context.ck;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      onTap: onTap,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(MiradorTokens.pillRadius),
            color: selected ? tokens.chosen : ck.bg,
            border: Border.all(
              color: selected ? tokens.chosen : tokens.hairline,
            ),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w600,
              color: selected ? tokens.onChosen : ck.textPrimary,
            ),
          ),
        ),
      ),
    );
  }
}
