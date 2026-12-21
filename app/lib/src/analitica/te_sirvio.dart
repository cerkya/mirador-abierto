import 'package:core/core.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'analitica_cubit.dart';

/// The "¿Te sirvió?" row under a finished Revisar result. It shows only
/// while usage data is on, and the answer goes through [IAnalyticsService].
class TeSirvio extends StatefulWidget {
  /// Creates the row for the Revisar screen named [pantalla].
  const TeSirvio({required this.pantalla, super.key});

  /// `empresa`, `medicina` or `clinica`.
  final String pantalla;

  @override
  State<TeSirvio> createState() => _TeSirvioState();
}

class _TeSirvioState extends State<TeSirvio> {
  var _answered = false;

  void _answer(bool yes) {
    context.read<IAnalyticsService>().capture(
      'te_sirvio',
      properties: {'pantalla': widget.pantalla, 'respuesta': yes ? 'si' : 'no'},
    );
    setState(() => _answered = true);
  }

  @override
  Widget build(BuildContext context) {
    final analitica = context.watch<AnaliticaCubit>().state;
    if (!analitica.available || !analitica.on) return const SizedBox.shrink();
    final text = Theme.of(context).textTheme;
    if (_answered) {
      return Padding(
        padding: const EdgeInsets.only(top: 16),
        child: Semantics(
          liveRegion: true,
          child: Text('Gracias por contarnos.', style: text.bodyLarge),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text(
              '¿Te sirvió?',
              style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: CkButton(
                  label: 'Sí',
                  variant: CkButtonVariant.secondary,
                  fullWidth: true,
                  onPressed: () => _answer(true),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: CkButton(
                  label: 'No',
                  variant: CkButtonVariant.secondary,
                  fullWidth: true,
                  onPressed: () => _answer(false),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
