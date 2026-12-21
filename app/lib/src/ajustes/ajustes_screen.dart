import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../analitica/analitica_cubit.dart';
import '../empresas/revisar_screen.dart';
import '../medicinas/aviso_medico.dart';
import '../settings/movilidad_screen.dart';
import '../settings/settings.dart';
import '../settings/settings_cubit.dart';
import '../ui/mirador_header.dart';
import 'ajustes_widgets.dart';
import 'apoya_screen.dart';
import 'letra_screen.dart';
import 'municipio_screen.dart';
import 'tema_screen.dart';

const privacyUrl = 'https://api-mirador.cerkya.com/privacidad';
const siguenos = [
  (titulo: 'X', detalle: '@cerkyaapp', url: 'https://x.com/cerkyaapp'),
  (
    titulo: 'Instagram',
    detalle: '@cerkyaapp',
    url: 'https://instagram.com/cerkyaapp',
  ),
  (
    titulo: 'TikTok',
    detalle: '@cerkyaapp',
    url: 'https://www.tiktok.com/@cerkyaapp',
  ),
  (
    titulo: 'Threads',
    detalle: '@cerkyaapp',
    url: 'https://www.threads.net/@cerkyaapp',
  ),
  (
    titulo: 'YouTube',
    detalle: '@cerkyaapp',
    url: 'https://www.youtube.com/@cerkyaapp',
  ),
  (
    titulo: 'LinkedIn',
    detalle: 'cerkyaapp',
    url: 'https://www.linkedin.com/company/cerkyaapp',
  ),
];
const codigoUrl = 'https://github.com/cerkya/mirador-abierto';
const independentNotice =
    'Mirador es una aplicación independiente de CERKYA S.A.S. No es una '
    'aplicación del Estado colombiano, no pertenece a ninguna entidad pública '
    'y no habla en su nombre. Los datos vienen de fuentes públicas; cada '
    'pantalla muestra su fuente y su fecha.';

class AjustesScreen extends StatelessWidget {
  const AjustesScreen({this.enTab = false, super.key});

  final bool enTab;

  String _movilidad(Set<Movilidad>? movilidad) {
    final elegidas = [
      for (final how in Movilidad.values)
        if (movilidad?.contains(how) ?? false) how.corto,
    ];
    return elegidas.isEmpty ? 'Elegir cómo te mueves' : elegidas.join(' · ');
  }

  void _open(BuildContext context, Widget screen) => Navigator.of(
    context,
  ).push(MaterialPageRoute<void>(builder: (_) => screen));

  Future<void> _abrir(BuildContext context, String url) async {
    final opener = context.read<UrlOpener>();
    final messenger = ScaffoldMessenger.of(context);
    final opened = await opener(Uri.parse(url));
    if (!opened) {
      messenger.showSnackBar(
        const SnackBar(content: Text('No pudimos abrir la página.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<SettingsCubit>();
    return Scaffold(
      appBar: enTab ? null : AppBar(title: const Text('Ajustes')),
      body: BlocBuilder<SettingsCubit, SettingsState>(
        builder: (context, s) => ListView(
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            if (enTab)
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: miradorGutter),
                child: MiradorHeader(title: 'Ajustes'),
              ),
            const GroupHeader('Tu día'),
            const MunicipioTile(),
            ListTile(
              minTileHeight: 56,
              leading: const Icon(CkIcons.navigation),
              title: const Text('Cómo te mueves'),
              subtitle: Text(_movilidad(s.movilidad)),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => abrirMovilidad(context),
            ),
            const GroupHeader('Pantalla'),
            ListTile(
              minTileHeight: 56,
              leading: const Icon(Icons.brightness_6_outlined),
              title: const Text('Tema'),
              subtitle: Text(s.theme.label),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _open(context, const TemaScreen()),
            ),
            ListTile(
              minTileHeight: 56,
              leading: const Icon(Icons.text_fields),
              title: const Text('Tamaño de letra'),
              subtitle: Text(s.textSize.label),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _open(context, const LetraScreen()),
            ),
            const GroupHeader('Cómo se usa'),
            MergeSemantics(
              child: ListTile(
                minTileHeight: 56,
                title: const Text('Leer cada pantalla en voz alta'),
                subtitle: const Text('Con la voz de tu celular, sin internet.'),
                trailing: CkSwitch(
                  value: s.autoRead,
                  onChanged: cubit.setAutoRead,
                ),
                onTap: () => cubit.setAutoRead(!s.autoRead),
              ),
            ),
            const GroupHeader('Tus datos'),
            MergeSemantics(
              child: ListTile(
                minTileHeight: 56,
                title: const Text('Número de esta instalación'),
                subtitle: SelectableText(
                  s.installNumber,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: context.ck.textPrimary,
                    letterSpacing: 1.5,
                  ),
                ),
              ),
            ),
            const GroupNote(
              'Es un número al azar, no tiene tu nombre ni tu teléfono. '
              'Sirve si nos escribes para pedir ayuda.',
            ),
            const GroupNote(
              'Casi todo funciona en tu celular. Solo consultamos los datos públicos.',
            ),
            const GroupNote(
              'Sin cuenta: lo que guardas está en este teléfono.',
            ),
            BlocBuilder<AnaliticaCubit, AnaliticaState>(
              builder: (context, analitica) {
                if (!analitica.available) return const SizedBox.shrink();
                final toggle = context.read<AnaliticaCubit>().set;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    MergeSemantics(
                      child: ListTile(
                        minTileHeight: 56,
                        title: const Text('Ayudar a mejorar Mirador'),
                        subtitle: const Text(
                          'Envía qué pantallas usas y los reportes de fallos, '
                          'sin tu nombre ni tu teléfono.',
                        ),
                        trailing: CkSwitch(
                          value: analitica.on,
                          onChanged: toggle,
                        ),
                        onTap: () => toggle(!analitica.on),
                      ),
                    ),
                    const GroupNote(
                      'Está apagado hasta que lo actives. Si lo apagas, '
                      'dejamos de enviar y tu celular usa un identificador '
                      'nuevo.',
                    ),
                  ],
                );
              },
            ),
            const GroupHeader('Mirador'),
            ListTile(
              minTileHeight: 56,
              leading: const Icon(Icons.favorite_outline),
              title: const Text('Apoya a Mirador'),
              subtitle: const Text('Aporta lo que quieras con Bre-B.'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _open(context, const ApoyaScreen()),
            ),
            const GroupHeader('Colabora o síguenos'),
            for (final red in siguenos)
              ListTile(
                minTileHeight: 56,
                title: Text(red.titulo),
                subtitle: Text(red.detalle),
                trailing: const Icon(Icons.open_in_new),
                onTap: () => _abrir(context, red.url),
              ),
            ListTile(
              minTileHeight: 56,
              title: const Text('Colabora con el código'),
              subtitle: const Text('Mirador abierto en GitHub.'),
              trailing: const Icon(Icons.open_in_new),
              onTap: () => _abrir(context, codigoUrl),
            ),
            const GroupHeader('Acerca de Mirador'),
            ListTile(
              minTileHeight: 56,
              leading: const Icon(Icons.privacy_tip_outlined),
              title: const Text('Política de privacidad'),
              trailing: const Icon(Icons.open_in_new),
              onTap: () => _abrir(context, privacyUrl),
            ),
            const GroupNote(
              'Una vez al mes cada instalación envía un aviso vacío de '
              '"estoy activa". El servidor solo suma 1 al contador de ese '
              'mes: sin número de instalación y sin guardar la IP. Cuenta '
              'todas las instalaciones.',
            ),
            const GroupNote(independentNotice),
            const GroupNote(avisoMedicoText),
          ],
        ),
      ),
    );
  }
}
