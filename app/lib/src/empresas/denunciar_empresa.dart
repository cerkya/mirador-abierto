import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../ui/mirador_tokens.dart';
import 'revisar_screen.dart' show UrlOpener;

final superfinancieraQueja = Uri.parse(
  'https://www.superfinanciera.gov.co/formulesuqueja/faces/registro/registro.xhtml',
);
final policiaCaiVirtual = Uri.parse('https://caivirtual.policia.gov.co');

class DenunciarEmpresa extends StatelessWidget {
  const DenunciarEmpresa({super.key});

  Future<void> _choose(BuildContext context) {
    final open = context.read<UrlOpener>();
    return showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                header: true,
                child: Text(
                  '¿Dónde quieres denunciar?',
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w600,
                    color: sheet.ck.textPrimary,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              _Destino(
                titulo: 'Superfinanciera',
                detalle: 'Queja de consumo',
                onTap: () {
                  Navigator.of(sheet).pop();
                  open(superfinancieraQueja);
                },
              ),
              _Destino(
                titulo: 'Policía (CAI virtual)',
                detalle: 'Denuncia en línea',
                onTap: () {
                  Navigator.of(sheet).pop();
                  open(policiaCaiVirtual);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.mirador;
    final ck = context.ck;
    return Semantics(
      button: true,
      onTap: () => _choose(context),
      label:
          'Denunciar esta empresa. Superfinanciera (queja de consumo) o '
          'Policía (CAI virtual)',
      excludeSemantics: true,
      child: InkWell(
        key: const ValueKey('denunciar-row'),
        borderRadius: BorderRadius.circular(16),
        onTap: () => _choose(context),
        child: Container(
          constraints: const BoxConstraints(minHeight: 64),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: tokens.link, width: 1.5),
          ),
          child: Row(
            children: [
              Icon(CkIcons.flag, size: 20, color: tokens.link),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Denunciar esta empresa',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                        color: tokens.link,
                      ),
                    ),
                    Text(
                      'Superfinanciera (queja de consumo) o Policía (CAI virtual)',
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.35,
                        color: ck.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(CkIcons.chevronRight, size: 17, color: ck.textSecondary),
            ],
          ),
        ),
      ),
    );
  }
}

class _Destino extends StatelessWidget {
  const _Destino({
    required this.titulo,
    required this.detalle,
    required this.onTap,
  });

  final String titulo;
  final String detalle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ck = context.ck;
    return Semantics(
      button: true,
      onTap: onTap,
      label: '$titulo. $detalle',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      titulo,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                        color: ck.textPrimary,
                      ),
                    ),
                    Text(
                      detalle,
                      style: TextStyle(fontSize: 14, color: ck.textSecondary),
                    ),
                  ],
                ),
              ),
              Icon(CkIcons.chevronRight, size: 17, color: ck.textSecondary),
            ],
          ),
        ),
      ),
    );
  }
}
