import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../settings/municipio.dart';
import '../settings/municipio_cercano.dart';
import '../settings/municipio_copy.dart';
import '../settings/settings_cubit.dart';
import '../ui/mirador_card.dart';
import '../ui/mirador_tokens.dart';

/// Asks on Hoy whether the person is in the town nearest to the phone, with
/// [espacio] below it; nothing when there is no town to offer.
class MunicipioSugerencia extends StatelessWidget {
  const MunicipioSugerencia({required this.espacio, super.key});

  final Widget espacio;

  @override
  Widget build(BuildContext context) {
    final cercano = context.select<MunicipioCercanoCubit, Municipio?>(
      (c) => c.state.cercano,
    );
    final sugerido = context.select<SettingsCubit, Municipio?>(
      (c) => municipioSugerido(c.state, cercano),
    );
    if (sugerido == null) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [_Tarjeta(sugerido), espacio],
    );
  }
}

class _Tarjeta extends StatelessWidget {
  const _Tarjeta(this.municipio);

  final Municipio municipio;

  @override
  Widget build(BuildContext context) {
    final tokens = context.mirador;
    final settings = context.read<SettingsCubit>();
    return MiradorCard(
      key: const ValueKey('hoy-municipio'),
      radius: 28,
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(CkIcons.location, size: 22, color: tokens.link),
              const SizedBox(width: 8),
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    municipioSugerenciaTitulo(municipio.consulta),
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: tokens.link,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            municipioSugerenciaDetalle(municipio.etiqueta),
            style: TextStyle(
              fontSize: 17,
              height: 1.35,
              color: context.ck.textSecondary,
            ),
          ),
          const SizedBox(height: 16),
          CkButton(
            label: municipioSugerenciaUsar(municipio.consulta),
            fullWidth: true,
            onPressed: () => settings.setMunicipio(municipio),
          ),
          const SizedBox(height: 8),
          CkButton(
            label: municipioSugerenciaNo,
            variant: CkButtonVariant.ghost,
            fullWidth: true,
            onPressed: () => settings.descartarMunicipio(municipio.codigo),
          ),
        ],
      ),
    );
  }
}
