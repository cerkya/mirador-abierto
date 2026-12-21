import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../hoy/hoy_copy.dart';
import '../paraderos/device_location.dart';
import '../settings/municipio.dart';
import '../settings/municipio_cercano.dart';
import '../settings/municipio_copy.dart';
import '../settings/municipio_cubit.dart';
import '../settings/settings.dart';
import '../settings/settings_cubit.dart';
import 'ajustes_widgets.dart';

/// Opens the town picker on top of the current screen.
void abrirMunicipio(BuildContext context) {
  context.read<MunicipioCercanoCubit>().revisar();
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => BlocProvider(
        create: (_) => MunicipioPickerCubit(
          context.read<MunicipiosCatalog>(),
          context.read<DeviceLocation>(),
        ),
        child: const MunicipioScreen(),
      ),
    ),
  );
}

class MunicipioScreen extends StatelessWidget {
  const MunicipioScreen({super.key});

  void _elegir(BuildContext context, Municipio municipio) {
    context.read<SettingsCubit>().setMunicipio(municipio);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final picker = context.read<MunicipioPickerCubit>();
    final text = Theme.of(context).textTheme;
    final actual = context.select<SettingsCubit, Municipio>(
      (c) => c.state.municipio,
    );
    final cercano = context.select<MunicipioCercanoCubit, Municipio?>(
      (c) => c.state.cercano,
    );
    return BlocListener<MunicipioPickerCubit, MunicipioPickerState>(
      listenWhen: (antes, ahora) =>
          ahora.ubicado != null && ahora.ubicado != antes.ubicado,
      listener: (context, state) =>
          context.read<SettingsCubit>().setMunicipio(state.ubicado!),
      child: Scaffold(
        appBar: AppBar(title: const Text(municipioTitle)),
        body: BlocBuilder<MunicipioPickerCubit, MunicipioPickerState>(
          builder: (context, state) => ListView(
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              const GroupNote(municipioAyuda),
              const GroupHeader(municipioActualTitle),
              ChoiceRow(
                title: actual.etiqueta,
                selected: true,
                onTap: () => _elegir(context, actual),
              ),
              if (cercano != null && cercano.codigo != actual.codigo) ...[
                const GroupHeader(municipioCercaTitle),
                ChoiceRow(
                  title: cercano.etiqueta,
                  selected: false,
                  onTap: () => _elegir(context, cercano),
                ),
              ],
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                child: CkButton(
                  label: municipioUbicacionBoton,
                  icon: CkIcons.navigation,
                  variant: CkButtonVariant.secondary,
                  fullWidth: true,
                  onPressed: state.ubicando ? null : picker.usarUbicacion,
                ),
              ),
              const GroupNote(municipioUbicacionNota),
              if (_aviso(state) case final aviso?)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: Semantics(
                    liveRegion: true,
                    child: Text(aviso, style: text.bodyLarge),
                  ),
                ),
              if (state.problema == UbicacionProblema.denegadaSiempre)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: CkButton(
                    label: municipioAbrirAjustes,
                    icon: CkIcons.settings,
                    variant: CkButtonVariant.secondary,
                    fullWidth: true,
                    onPressed: picker.abrirAjustes,
                  ),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
                child: CkInput(
                  label: municipioBuscarLabel,
                  placeholder: municipioBuscarPlaceholder,
                  icon: CkIcons.search,
                  textInputAction: TextInputAction.search,
                  onChanged: picker.buscar,
                ),
              ),
              if (state.texto.trim().isNotEmpty && state.resultados.isEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: Semantics(
                    liveRegion: true,
                    child: Text(
                      municipioSinResultados(state.texto),
                      style: text.bodyLarge,
                    ),
                  ),
                ),
              for (final m in state.resultados)
                ChoiceRow(
                  title: m.etiqueta,
                  selected: m.codigo == actual.codigo,
                  onTap: () => _elegir(context, m),
                ),
              const GroupNote(municipioFuente),
            ],
          ),
        ),
      ),
    );
  }

  String? _aviso(MunicipioPickerState state) {
    if (state.ubicando) return municipioUbicandoMessage;
    if (state.problema case final problema?) return ubicacionMensaje(problema);
    if (state.ubicado case final m?) return municipioUbicadoMessage(m.etiqueta);
    return null;
  }
}

/// The Ajustes row that shows the person's town and opens the picker.
class MunicipioTile extends StatelessWidget {
  const MunicipioTile({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocSelector<SettingsCubit, SettingsState, Municipio>(
      selector: (s) => s.municipio,
      builder: (context, municipio) => ListTile(
        minTileHeight: 56,
        leading: const Icon(CkIcons.location),
        title: const Text(municipioTitle),
        subtitle: Text(municipio.etiqueta),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => abrirMunicipio(context),
      ),
    );
  }
}
