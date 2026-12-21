import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../empresas/revisar_screen.dart';
import 'tullave_copy.dart';

/// Opens the screen that explains how to recharge a TuLlave card.
Future<void> abrirTuLlave(BuildContext context) => Navigator.of(
  context,
).push(MaterialPageRoute<void>(builder: (_) => const TuLlaveScreen()));

/// How to recharge TuLlave from the phone, with links to the official
/// channels. It checks no balance and sends nothing.
class TuLlaveScreen extends StatelessWidget {
  const TuLlaveScreen({super.key});

  Future<void> _abrir(BuildContext context, String url) async {
    final opener = context.read<UrlOpener>();
    final messenger = ScaffoldMessenger.of(context);
    final opened = await opener(Uri.parse(url));
    if (!opened) {
      messenger.showSnackBar(SnackBar(content: Text(tullaveNoAbrio(url))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final cuerpo = text.bodyLarge?.copyWith(color: context.ck.textPrimary);
    return Scaffold(
      appBar: AppBar(title: const Text(tullaveTitulo)),
      body: ListView(
        key: const ValueKey('screen-tullave'),
        padding: const EdgeInsets.only(top: 16, bottom: 32),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Semantics(
                  header: true,
                  child: Text(tullavePasosTitulo, style: text.titleMedium),
                ),
                const SizedBox(height: 8),
                for (final (i, paso) in tullavePasos.indexed)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: MergeSemantics(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(
                            width: 28,
                            child: Text('${i + 1}.', style: cuerpo),
                          ),
                          Expanded(child: Text(paso, style: cuerpo)),
                        ],
                      ),
                    ),
                  ),
                const SizedBox(height: 12),
                Semantics(
                  header: true,
                  child: Text(tullaveEnlacesTitulo, style: text.titleMedium),
                ),
              ],
            ),
          ),
          for (final enlace in tullaveEnlaces)
            ListTile(
              minTileHeight: 56,
              title: Text(enlace.titulo),
              subtitle: Text(enlace.detalle),
              trailing: const Icon(CkIcons.openInNew),
              onTap: () => _abrir(context, enlace.url),
            ),
        ],
      ),
    );
  }
}
