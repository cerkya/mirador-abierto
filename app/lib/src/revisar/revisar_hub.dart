import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../clinicas/clinicas_screen.dart';
import '../empresas/revisar_screen.dart';
import '../medicinas/medicinas_screen.dart';
import '../obras/obras_screen.dart';
import '../quejas/quejas_screen.dart';
import '../ui/mirador_header.dart';
import '../ui/mirador_segmented_control.dart';
import '../ui/mirador_tokens.dart';
import 'revisar_mode_cubit.dart';

const _modos = [
  (RevisarMode.empresa, 'Empresa'),
  (RevisarMode.medicina, 'Medicina'),
  (RevisarMode.clinica, 'Clínica'),
  (RevisarMode.obra, 'Obra'),
  (RevisarMode.queja, 'Quejas'),
];

class RevisarHub extends StatelessWidget {
  const RevisarHub({super.key});

  @override
  Widget build(BuildContext context) {
    final mode = context.watch<RevisarModeCubit>().state;
    return Column(
      children: [
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: miradorGutter),
          child: MiradorHeader(
            title: 'Revisar',
            subtitle: 'Antes de confiar o de pagar',
          ),
        ),
        const SizedBox(height: 10),
        _Modos(
          selected: mode,
          onSelected: (m) => context.read<RevisarModeCubit>().choose(m),
        ),
        Expanded(
          child: switch (mode) {
            RevisarMode.empresa => const RevisarScreen(),
            RevisarMode.medicina => const MedicinasScreen(),
            RevisarMode.obra => const ObrasScreen(),
            RevisarMode.clinica => const ClinicasScreen(),
            RevisarMode.queja => const QuejasScreen(
              key: ValueKey('screen-quejas'),
            ),
          },
        ),
      ],
    );
  }
}

class _Modos extends StatelessWidget {
  const _Modos({required this.selected, required this.onSelected});

  final RevisarMode selected;
  final ValueChanged<RevisarMode> onSelected;

  @override
  Widget build(BuildContext context) {
    final escalado = MediaQuery.textScalerOf(context).scale(16) > 16;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: miradorGutter),
      child: escalado
          ? Wrap(
              key: const ValueKey('revisar-modos'),
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final (modo, label) in _modos)
                  _Pildora(
                    label: label,
                    selected: modo == selected,
                    onTap: () => onSelected(modo),
                  ),
              ],
            )
          : MiradorSegmentedControl(
              key: const ValueKey('revisar-modos'),
              labels: [for (final (_, label) in _modos) label],
              selectedIndex: _modos.indexWhere((m) => m.$1 == selected),
              onSelected: (i) => onSelected(_modos[i].$1),
            ),
    );
  }
}

class _Pildora extends StatelessWidget {
  const _Pildora({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.mirador;
    return Semantics(
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      label: label,
      onTap: onTap,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(
            minHeight: MiradorSegmentedControl.height,
            minWidth: 44,
          ),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(MiradorTokens.pillRadius),
            color: selected ? tokens.chosen : tokens.soft,
          ),
          child: Text(
            label,
            maxLines: 1,
            style: TextStyle(
              fontSize: 15,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
              color: selected ? tokens.onChosen : context.ck.textPrimary,
            ),
          ),
        ),
      ),
    );
  }
}
