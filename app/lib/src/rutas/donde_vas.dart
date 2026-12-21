import 'dart:async';

import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../lugares/sitio.dart';
import '../paraderos/paradero.dart';
import '../read_aloud/read_aloud_cubit.dart';
import 'rutas_copy.dart';
import 'rutas_cubit.dart';
import 'rutas_screen.dart';

/// How many recent destinations Moverme shows as chips.
const recientesEnMoverme = 3;

/// Opens the planner on «Hasta», or plans at once to [hasta], the stop a
/// recent [sitio] is sent as.
Future<void> abrirRutas(
  BuildContext context, {
  Paradero? hasta,
  Sitio? sitio,
}) async {
  final rutas = context.read<RutasCubit>();
  final navigator = Navigator.of(context);
  await context.read<ReadAloudCubit>().stop();
  unawaited(rutas.abrir(hasta: hasta, sitio: sitio));
  await navigator.push(
    MaterialPageRoute<void>(builder: (_) => const RutasScreen()),
  );
}

/// The 56 dp field-button that opens the planner.
class DondeVasCampo extends StatelessWidget {
  const DondeVasCampo({
    this.texto = dondeVasCampo,
    this.etiqueta = '$dondeVas $dondeVasCampo',
    super.key,
  });

  final String texto;
  final String etiqueta;

  @override
  Widget build(BuildContext context) {
    final ck = context.ck;
    final shape = BorderRadius.circular(CkRadius.lg);
    return Semantics(
      container: true,
      button: true,
      label: etiqueta,
      onTap: () => abrirRutas(context),
      excludeSemantics: true,
      child: Material(
        color: ck.surface,
        shape: RoundedRectangleBorder(
          borderRadius: shape,
          side: BorderSide(color: ck.controlBorder, width: 1.5),
        ),
        child: InkWell(
          key: const ValueKey('donde-vas-campo'),
          borderRadius: shape,
          onTap: () => abrirRutas(context),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  Icon(CkIcons.search, size: 22, color: ck.textMuted),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      texto,
                      style: TextStyle(fontSize: 17, color: ck.textMuted),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The inside of Moverme's «¿A dónde vas?» card: the field-button and the
/// last destinations, each one tap from a plan.
class DondeVasContenido extends StatelessWidget {
  const DondeVasContenido({required this.recientes, super.key});

  final List<LugarEncontrado> recientes;

  @override
  Widget build(BuildContext context) {
    final chips = recientes.take(recientesEnMoverme).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const DondeVasCampo(),
        if (chips.isNotEmpty) ...[
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            children: [
              for (final l in chips)
                ObjetivoMinimo(
                  onTap: () =>
                      abrirRutas(context, hasta: l.paradero, sitio: l.sitio),
                  child: CkChip(
                    key: ValueKey('reciente-${l.sitio?.id ?? l.paradero.id}'),
                    label: l.sitio?.nombre ?? l.paradero.nombre,
                    icon: CkIcons.history,
                    onTap: () =>
                        abrirRutas(context, hasta: l.paradero, sitio: l.sitio),
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

/// Hoy's «¿A dónde vas?» field-button, under «Tu próximo bus»; nothing while
/// the planner cannot open.
class DondeVasHoy extends StatefulWidget {
  const DondeVasHoy({super.key});

  @override
  State<DondeVasHoy> createState() => _DondeVasHoyState();
}

class _DondeVasHoyState extends State<DondeVasHoy> {
  @override
  void initState() {
    super.initState();
    context.read<RutasCubit>().prepare();
  }

  @override
  Widget build(BuildContext context) {
    final disponible = context.select<RutasCubit, bool>(
      (c) => c.state.disponible,
    );
    if (!disponible) return const SizedBox.shrink();
    return const Padding(
      padding: EdgeInsets.only(top: 16),
      child: DondeVasCampo(
        key: ValueKey('hoy-donde-vas'),
        texto: dondeVas,
        etiqueta: dondeVas,
      ),
    );
  }
}

/// Gives [child] a 48 dp tap target without changing how it looks.
class ObjetivoMinimo extends StatelessWidget {
  const ObjetivoMinimo({required this.child, required this.onTap, super.key});

  final Widget child;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    excludeFromSemantics: true,
    onTap: onTap,
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
      child: Align(widthFactor: 1, heightFactor: 1, child: child),
    ),
  );
}
