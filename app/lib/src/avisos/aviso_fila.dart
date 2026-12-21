import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';

import '../ui/mirador_tokens.dart';
import 'avisos.dart';

IconData avisoIcono(Aviso aviso) => switch (aviso.tipo) {
  AvisoTipo.recordatorio => CkIcons.schedule,
  AvisoTipo.queja => CkIcons.pending,
};

class FilaDeAviso extends StatelessWidget {
  const FilaDeAviso({
    required this.icono,
    required this.titulo,
    required this.detalle,
    this.vencido = false,
    this.cuando,
    super.key,
  });

  factory FilaDeAviso.de(Aviso aviso, {Key? key}) => FilaDeAviso(
    key: key,
    icono: avisoIcono(aviso),
    titulo: aviso.titulo,
    detalle: aviso.detalle,
    cuando: aviso.cuando,
    vencido: aviso.vencido,
  );

  final IconData icono;
  final String titulo;
  final String detalle;
  final String? cuando;
  final bool vencido;

  @override
  Widget build(BuildContext context) {
    final ck = context.ck;
    final tokens = context.mirador;
    final tono = vencido ? tokens.statusRed : tokens.link;
    return Semantics(
      container: true,
      label: [titulo, detalle, ?cuando].join('. '),
      excludeSemantics: true,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 64),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: tokens.soft,
                  shape: BoxShape.circle,
                ),
                child: Icon(icono, size: 22, color: tono),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      titulo,
                      style: TextStyle(
                        fontSize: 18,
                        height: 1.25,
                        fontWeight: FontWeight.w500,
                        color: ck.textPrimary,
                      ),
                    ),
                    Text(
                      detalle,
                      style: TextStyle(
                        fontSize: 15,
                        height: 1.3,
                        color: ck.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              if (cuando != null) ...[
                const SizedBox(width: 10),
                Text(
                  cuando!,
                  textAlign: TextAlign.end,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                    color: vencido ? tokens.statusRed : ck.textSecondary,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class SeparadorDeFilas extends StatelessWidget {
  const SeparadorDeFilas({super.key});

  @override
  Widget build(BuildContext context) => Divider(
    height: 1,
    thickness: 1,
    indent: 16,
    endIndent: 16,
    color: context.mirador.hairline,
  );
}
