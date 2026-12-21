import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../settings/settings.dart';
import '../settings/settings_cubit.dart';
import 'ajustes_widgets.dart';

class LetraScreen extends StatelessWidget {
  const LetraScreen({super.key});

  TextScaler _phoneScale(BuildContext context) =>
      MediaQueryData.fromView(View.of(context)).textScaler;

  String _subtitle(TextSize t, BuildContext context) => switch (t) {
    TextSize.small => 'Cabe más en la pantalla · 88 %',
    TextSize.normal =>
      'Igual que el teléfono · ahora ${_phoneScale(context).scale(100).round()} %',
    _ => '${(t.factor! * 100).round()} %',
  };

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Tamaño de letra')),
      body: BlocBuilder<SettingsCubit, SettingsState>(
        builder: (context, s) => ListView(
          children: [
            Container(
              margin: const EdgeInsets.all(16),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: context.ck.surfaceSunken,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Así se ve', style: text.titleSmall),
                  const SizedBox(height: 4),
                  Text('Tu bus llega en 4–7 min.', style: text.bodyLarge),
                ],
              ),
            ),
            for (final t in TextSize.values)
              ChoiceRow(
                title: t.label,
                subtitle: _subtitle(t, context),
                selected: s.textSize == t,
                onTap: () => context.read<SettingsCubit>().setTextSize(t),
              ),
          ],
        ),
      ),
    );
  }
}
