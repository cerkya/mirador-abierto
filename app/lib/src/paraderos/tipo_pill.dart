import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';

import '../ui/mirador_tokens.dart';
import 'paradero.dart';

/// The TM, SITP or other mark of a stop, on the tokens Moverme uses.
class TipoPill extends StatelessWidget {
  const TipoPill({required this.tipo, super.key});

  final ParaderoTipo tipo;

  @override
  Widget build(BuildContext context) {
    final tokens = context.mirador;
    final (label, fill, ink) = switch (tipo) {
      ParaderoTipo.troncal => ('TM', tokens.routePill, tokens.onRoutePill),
      ParaderoTipo.zonal => ('SITP', tokens.chosen, tokens.onChosen),
      ParaderoTipo.otro => (tipo.label, tokens.soft, context.ck.textPrimary),
    };
    return Container(
      constraints: const BoxConstraints(minWidth: 44, minHeight: 36),
      padding: const EdgeInsets.symmetric(horizontal: 8),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        label,
        maxLines: 1,
        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: ink),
      ),
    );
  }
}
