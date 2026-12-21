import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../avisos/aviso_fila.dart';
import '../avisos/avisos.dart';
import '../medicinas/recordatorios_cubit.dart';
import '../paraderos/paraderos_cubit.dart';
import '../quejas/mis_quejas_cubit.dart';
import '../ui/mirador_card.dart';
import '../ui/mirador_tokens.dart';

const loDeHoyTitle = 'Lo de hoy';
const loDeHoyEmpty =
    'Nada pendiente por ahora. Cuando guardes una queja o un recordatorio '
    'de medicina, lo verás aquí.';
const _maxQuejas = 2;
const _maxRecordatorios = 2;

class LoDeHoyCard extends StatelessWidget {
  const LoDeHoyCard({super.key});

  @override
  Widget build(BuildContext context) {
    final tokens = context.mirador;
    final quejas = context.watch<MisQuejasCubit>().state;
    final recordatorios = context.watch<RecordatoriosCubit>().state.items;
    final cerca = context.watch<ParaderosCubit>().state.results;
    final filas = <Widget>[
      if (cerca.isNotEmpty)
        FilaDeAviso(
          icono: CkIcons.location,
          titulo: cerca.first.paradero.nombre,
          detalle:
              'Paradero más cercano, a ${cerca.first.minutosCaminando} min '
              'caminando',
        ),
      for (final q in quejas.items.take(_maxQuejas))
        FilaDeAviso.de(quejaAviso(q, quejas.hoy)),
      for (final r in recordatorios.take(_maxRecordatorios))
        FilaDeAviso.de(recordatorioAviso(r)),
    ];
    return MiradorCard(
      key: const ValueKey('lo-de-hoy'),
      radius: 28,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
            child: Row(
              children: [
                Icon(CkIcons.schedule, size: 22, color: tokens.link),
                const SizedBox(width: 8),
                Semantics(
                  header: true,
                  child: Text(
                    loDeHoyTitle,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: tokens.link,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (filas.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
              child: Semantics(
                liveRegion: true,
                child: Text(
                  loDeHoyEmpty,
                  style: TextStyle(
                    fontSize: 17,
                    height: 1.35,
                    color: context.ck.textSecondary,
                  ),
                ),
              ),
            )
          else
            for (var i = 0; i < filas.length; i++) ...[
              if (i > 0) const SeparadorDeFilas(),
              filas[i],
            ],
          const SizedBox(height: 4),
        ],
      ),
    );
  }
}
