import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'municipio.dart';
import 'settings.dart';
import 'settings_cubit.dart';

/// Fills a town field with the town chosen in Ajustes, and follows a new
/// choice while the field still holds the old one or nothing.
class MunicipioCampo {
  MunicipioCampo(this._controller);

  final TextEditingController _controller;
  String? _llenado;

  void llenar(BuildContext context) =>
      _poner(context.read<SettingsCubit>().state.municipioElegido);

  Widget escuchar(Widget child) => BlocListener<SettingsCubit, SettingsState>(
    listenWhen: (antes, ahora) =>
        antes.municipioElegido != ahora.municipioElegido,
    listener: (context, settings) {
      final escrito = _controller.text.trim();
      if (escrito.isEmpty || escrito == _llenado) {
        _poner(settings.municipioElegido);
      }
    },
    child: child,
  );

  void _poner(Municipio? municipio) {
    if (municipio == null) return;
    _controller.text = municipio.consulta;
    _llenado = municipio.consulta;
  }
}
