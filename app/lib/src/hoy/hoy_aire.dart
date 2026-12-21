import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../paraderos/geo.dart';
import '../ui/mirador_tokens.dart';
import 'aire_bars.dart';
import 'aire_cubit.dart';
import 'aire_screen.dart';
import 'hoy_copy.dart';
import 'hoy_widgets.dart';

class AireGrande extends StatelessWidget {
  const AireGrande({required this.encabezado, super.key});

  final String encabezado;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<AireCubit>();
    return BlocBuilder<AireCubit, AireState>(
      builder: (context, state) {
        final cerca = state.status == AireStatus.result ? state.cerca : null;
        return Column(
          key: const ValueKey('hoy-aire-grande'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (cerca == null) ...[
              HoyEtiqueta(encabezado),
              hoyGap,
              ...aireSinResultado(state, cubit),
            ] else ...[
              AireLecturaVista(
                lecturas: cerca.lecturas,
                encabezado: encabezado,
                alto: 64,
                conLeyenda: false,
              ),
              hoyGap,
              Text(
                'Estación ${cerca.estacion.nombre}, a '
                '${distanceText(cerca.metros)}',
                style: TextStyle(fontSize: 15, color: context.ck.textSecondary),
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: () => abrirAire(context),
                  style: TextButton.styleFrom(
                    minimumSize: const Size(44, 44),
                    padding: EdgeInsets.zero,
                    foregroundColor: context.mirador.link,
                  ),
                  child: const Text(
                    'Ver el aire en detalle',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                  ),
                ),
              ),
            ],
            const HoyFuente(aireSource),
          ],
        );
      },
    );
  }
}

class AireFila extends StatelessWidget {
  const AireFila({super.key});

  @override
  Widget build(BuildContext context) {
    final tokens = context.mirador;
    return BlocBuilder<AireCubit, AireState>(
      builder: (context, state) {
        final cerca = state.status == AireStatus.result ? state.cerca : null;
        final Widget valor;
        if (cerca != null) {
          final e = cerca.estacion;
          valor = HoyValor(
            '${valorDeAire(cerca.lecturas.last)} · ${e.categoria.label}',
            color: colorDeAire(tokens, e.categoria),
          );
        } else if (state.status == AireStatus.locating ||
            state.status == AireStatus.loading) {
          valor = const HoyValor('Buscando…');
        } else {
          valor = HoyValor('Ver', color: tokens.link);
        }
        return HoyFila(
          key: const ValueKey('hoy-aire-fila'),
          titulo: 'Aire',
          detalle: 'Cerca de ti',
          trailing: valor,
          onTap: () => abrirAire(context),
        );
      },
    );
  }
}
