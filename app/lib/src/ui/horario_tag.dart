import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';

import 'mirador_tokens.dart';

class HorarioTag extends StatelessWidget {
  const HorarioTag({this.label = 'Horario', this.onCard = false, super.key});

  final String label;

  /// Draws the tag on a surface with a border, for use on a soft card.
  final bool onCard;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: onCard ? context.ck.surface : context.mirador.soft,
        border: onCard ? Border.all(color: context.ck.controlBorder) : null,
        borderRadius: BorderRadius.circular(MiradorTokens.pillRadius),
      ),
      child: Text(
        label,
        maxLines: 1,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w500,
          color: context.ck.textPrimary,
        ),
      ),
    );
  }
}
