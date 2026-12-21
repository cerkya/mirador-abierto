import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../mercado/mercado_copy.dart';
import '../ui/mirador_tokens.dart';
import 'dinero.dart';
import 'dinero_cubit.dart';
import 'hoy_copy.dart';
import 'hoy_widgets.dart';

/// Today's dollar (TRM) and this month's usura, from the last copy the phone
/// saved when it cannot refresh it.
class DineroBloque extends StatelessWidget {
  const DineroBloque({required this.ahora, super.key});

  /// The clock that says which day is today in Colombia.
  final DateTime Function() ahora;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<DineroCubit>();
    return BlocBuilder<DineroCubit, DineroState>(
      builder: (context, state) => Column(
        key: const ValueKey('hoy-dinero'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const HoyEtiqueta(dineroTitle),
          hoyGap,
          ...switch (state.status) {
            DineroStatus.loading => [
              Semantics(
                label: dineroLoadingMessage,
                child: const CkSkeletonGroup(
                  child: Column(
                    children: [
                      CkSkeletonBox(height: 56),
                      SizedBox(height: 8),
                      CkSkeletonBox(height: 56),
                    ],
                  ),
                ),
              ),
            ],
            DineroStatus.offline || DineroStatus.failure => [
              HoyMensaje(
                state.status == DineroStatus.offline
                    ? dineroOfflineMessage
                    : dineroFailureMessage,
              ),
              hoyGap,
              CkButton(
                label: 'Intentar otra vez',
                fullWidth: true,
                onPressed: cubit.retry,
              ),
            ],
            DineroStatus.ready => _listo(state),
          },
        ],
      ),
    );
  }

  List<Widget> _listo(DineroState state) {
    final dinero = state.dinero;
    if (dinero == null) return const [];
    final deHoy = state.trmDeHoy(ahora());
    final trm = dinero.trm;
    final tasas = dinero.tasas;
    final consumo = tasas?.consumo;
    final fuente = dineroFuente(dinero);
    return [
      if (state.desactualizado) ...[
        HoyMensaje(dineroGuardado(dinero.revisado), icon: CkIcons.info),
        hoyGap,
      ],
      if (trm == null)
        const HoyFila(titulo: dineroTrm, detalle: dineroNoDisponible)
      else
        HoyFila(
          titulo: deHoy ? dineroTrmHoy : dineroTrm,
          detalle: dineroTrmFecha(trm.fecha, deHoy: deHoy),
          trailing: HoyValor(pesosConCentavos(trm.valor)),
        ),
      if (tasas == null || consumo == null)
        const HoyFila(titulo: dineroUsura, detalle: dineroNoDisponible)
      else
        HoyFila(
          titulo: dineroUsura,
          detalle: dineroVigencia(tasas),
          trailing: HoyValor(porcentaje(consumo.usura)),
        ),
      if (tasas != null && tasas.otras.isNotEmpty)
        _OtrasTasas(otras: tasas.otras),
      if (fuente != null) HoyFuente('$fuente $dineroDatosAbiertos'),
    ];
  }
}

class _OtrasTasas extends StatefulWidget {
  const _OtrasTasas({required this.otras});

  final List<TasaModalidad> otras;

  @override
  State<_OtrasTasas> createState() => _OtrasTasasState();
}

class _OtrasTasasState extends State<_OtrasTasas> {
  bool _abierto = false;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          expanded: _abierto,
          child: HoyFila(
            titulo: dineroOtras,
            detalle: dineroOtrasDetalle(widget.otras.length),
            trailing: Icon(
              _abierto ? CkIcons.chevronUp : CkIcons.chevronDown,
              color: context.mirador.link,
            ),
            onTap: () => setState(() => _abierto = !_abierto),
          ),
        ),
        CkAnimatedSize(
          child: !_abierto
              ? const SizedBox(width: double.infinity)
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final m in widget.otras)
                      HoyFila(
                        titulo: nombreProducto(m.modalidad),
                        detalle: dineroModalidadDetalle(m),
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}
