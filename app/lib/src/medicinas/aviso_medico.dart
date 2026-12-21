import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';

const avisoMedicoText =
    'Mirador no es un dispositivo médico y no diagnostica, trata, cura ni '
    'previene ninguna enfermedad. La información viene de registros públicos '
    'y puede estar desactualizada. Consulta a tu médico o farmacéutico antes '
    'de tomar o cambiar un medicamento. Los recordatorios son un apoyo y no '
    'reemplazan las indicaciones de tu médico.';

class AvisoMedico extends StatelessWidget {
  const AvisoMedico({super.key});

  @override
  Widget build(BuildContext context) => Text(
    avisoMedicoText,
    style: Theme.of(
      context,
    ).textTheme.bodyMedium?.copyWith(color: context.ck.textSecondary),
  );
}
