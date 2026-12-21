import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

const breBKey = '@3133229643';

class ApoyaScreen extends StatelessWidget {
  const ApoyaScreen({super.key});

  Future<void> _copy(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    await Clipboard.setData(const ClipboardData(text: breBKey));
    messenger.showSnackBar(
      const SnackBar(content: Text('Copiamos la llave Bre-B.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final secondary = text.bodyMedium?.copyWith(
      color: context.ck.textSecondary,
    );
    return Scaffold(
      appBar: AppBar(title: const Text('Apoya a Mirador')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          Text(
            'Mirador es gratis y no tiene anuncios. Si te sirve, puedes '
            'aportar lo que quieras con Bre-B desde la app de tu banco.',
            style: text.bodyLarge,
          ),
          const SizedBox(height: 16),
          CkCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Llave Bre-B', style: secondary),
                const SizedBox(height: 4),
                SelectableText(
                  breBKey,
                  style: text.headlineSmall?.copyWith(
                    color: context.ck.textPrimary,
                    letterSpacing: 1,
                  ),
                ),
                const SizedBox(height: 16),
                CkButton(
                  label: 'Copiar la llave',
                  icon: Icons.copy,
                  fullWidth: true,
                  onPressed: () => _copy(context),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          Semantics(
            header: true,
            child: Text('Cómo enviar', style: text.titleMedium),
          ),
          const SizedBox(height: 8),
          Text('1. Copia la llave.', style: text.bodyLarge),
          const SizedBox(height: 4),
          Text(
            '2. Abre la app de tu banco y elige enviar con Bre-B.',
            style: text.bodyLarge,
          ),
          const SizedBox(height: 4),
          Text('3. Pega la llave y escribe el valor.', style: text.bodyLarge),
          const SizedBox(height: 24),
          Text(
            'El dinero llega a la cuenta personal de quien hace Mirador, '
            'no a una empresa. No es una donación con certificado para '
            'impuestos.',
            style: secondary,
          ),
          const SizedBox(height: 8),
          Text(
            'Mirador no ve tu banco ni tus datos: el envío pasa solo por tu '
            'banco.',
            style: secondary,
          ),
        ],
      ),
    );
  }
}
