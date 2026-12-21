import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../settings/settings.dart';
import '../settings/settings_cubit.dart';
import 'ajustes_widgets.dart';

class TemaScreen extends StatelessWidget {
  const TemaScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final phoneIsDark =
        MediaQuery.platformBrightnessOf(context) == Brightness.dark;
    final subtitles = {
      ThemeChoice.auto:
          'Igual que el teléfono (ahora: ${phoneIsDark ? 'oscuro' : 'claro'})',
    };
    return Scaffold(
      appBar: AppBar(title: const Text('Tema')),
      body: BlocBuilder<SettingsCubit, SettingsState>(
        builder: (context, s) => ListView(
          children: [
            for (final t in ThemeChoice.values)
              ChoiceRow(
                title: t.label,
                subtitle: subtitles[t],
                selected: s.theme == t,
                onTap: () => context.read<SettingsCubit>().setTheme(t),
              ),
            const GroupNote(
              'Automático cambia solo cuando tu teléfono pasa de día a noche.',
            ),
          ],
        ),
      ),
    );
  }
}
