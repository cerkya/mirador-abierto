import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../ui/mirador_card.dart';
import 'aviso_medico.dart';
import 'mirador_chip.dart';
import 'recordatorios.dart';
import 'recordatorios_cubit.dart';

/// "Recordarme tomarla" on a medicine verdict: pick daily times and save.
class RecordatorioPanel extends StatefulWidget {
  const RecordatorioPanel({required this.medicina, super.key});

  final String medicina;

  @override
  State<RecordatorioPanel> createState() => _RecordatorioPanelState();
}

class _RecordatorioPanelState extends State<RecordatorioPanel> {
  var _open = false;
  Set<HoraDelDia> _horas = {};

  void _start(Recordatorio? actual) => setState(() {
    _open = true;
    _horas = {...?actual?.horas};
  });

  Future<void> _save() async {
    final saved = await context.read<RecordatoriosCubit>().guardar(
      widget.medicina,
      _horas,
    );
    if (saved && mounted) setState(() => _open = false);
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return BlocBuilder<RecordatoriosCubit, RecordatoriosState>(
      builder: (context, state) {
        final actual = state.de(widget.medicina);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (actual != null && !_open)
              Text(
                'Te recordamos tomarla: ${unirHoras(actual.horas)}',
                style: text.bodyLarge,
              ),
            if (!_open) ...[
              const SizedBox(height: 8),
              CkButton(
                label: actual == null
                    ? 'Recordarme tomarla'
                    : 'Cambiar las horas',
                icon: CkIcons.clockAccess,
                variant: CkButtonVariant.secondary,
                fullWidth: true,
                onPressed: () => _start(actual),
              ),
            ] else ...[
              Semantics(
                header: true,
                child: Text('¿A qué horas?', style: text.titleMedium),
              ),
              const SizedBox(height: 4),
              Text(recordatoriosPrivacidad, style: text.bodyMedium),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final hora in HoraDelDia.opciones)
                    MiradorChip(
                      key: ValueKey('hora-${hora.etiqueta}'),
                      label: hora.etiqueta,
                      selected: _horas.contains(hora),
                      onTap: () => setState(() {
                        if (!_horas.remove(hora)) _horas.add(hora);
                      }),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              CkButton(
                label: 'Guardar recordatorio',
                fullWidth: true,
                onPressed: _horas.isEmpty ? null : _save,
              ),
              const SizedBox(height: 8),
              CkButton(
                label: 'Cancelar',
                variant: CkButtonVariant.ghost,
                fullWidth: true,
                onPressed: () => setState(() => _open = false),
              ),
            ],
            if (state.aviso case final aviso?) ...[
              const SizedBox(height: 12),
              Semantics(
                liveRegion: true,
                child: Text(aviso, style: text.bodyLarge),
              ),
            ],
            if (actual != null && !state.exacta) const _HoraExacta(),
          ],
        );
      },
    );
  }
}

class _HoraExacta extends StatelessWidget {
  const _HoraExacta();

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const SizedBox(height: 12),
      Text(
        recordatorioInexactoMessage,
        style: Theme.of(context).textTheme.bodyLarge,
      ),
      const SizedBox(height: 8),
      CkButton(
        label: 'Activar hora exacta',
        variant: CkButtonVariant.secondary,
        fullWidth: true,
        onPressed: () => context.read<RecordatoriosCubit>().activarHoraExacta(),
      ),
    ],
  );
}

/// The reminders the phone keeps, listed above the medicine search.
class TusRecordatorios extends StatelessWidget {
  const TusRecordatorios({super.key});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return BlocBuilder<RecordatoriosCubit, RecordatoriosState>(
      builder: (context, state) {
        if (state.items.isEmpty) return const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              child: Text('Tus recordatorios', style: text.titleMedium),
            ),
            const SizedBox(height: 8),
            for (final r in state.items)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: MiradorCard(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(r.medicina, style: text.titleSmall),
                      const SizedBox(height: 4),
                      Text(unirHoras(r.horas), style: text.bodyLarge),
                      const SizedBox(height: 8),
                      CkButton(
                        label: 'Quitar recordatorio',
                        variant: CkButtonVariant.ghost,
                        onPressed: () =>
                            context.read<RecordatoriosCubit>().quitar(r),
                      ),
                    ],
                  ),
                ),
              ),
            if (!state.exacta) const _HoraExacta(),
            const AvisoMedico(),
            const SizedBox(height: 16),
          ],
        );
      },
    );
  }
}
