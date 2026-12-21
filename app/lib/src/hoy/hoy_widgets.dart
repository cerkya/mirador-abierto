import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';

import '../ui/mirador_tokens.dart';

const hoyGap = SizedBox(height: 12);

class HoyMensaje extends StatelessWidget {
  const HoyMensaje(this.text, {this.icon, this.live = true, super.key});

  final String text;
  final IconData? icon;
  final bool live;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      fontSize: 17,
      height: 1.35,
      color: context.ck.textPrimary,
    );
    return Semantics(
      liveRegion: live,
      child: icon == null
          ? Text(text, style: style)
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, color: context.mirador.link),
                const SizedBox(width: 8),
                Expanded(child: Text(text, style: style)),
              ],
            ),
    );
  }
}

class HoyFuente extends StatelessWidget {
  const HoyFuente(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Text(
        text,
        style: TextStyle(fontSize: 13, color: context.ck.textMuted),
      ),
    );
  }
}

class HoyFila extends StatelessWidget {
  const HoyFila({
    required this.titulo,
    required this.detalle,
    this.trailing,
    this.onTap,
    super.key,
  });

  final String titulo;
  final String detalle;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final ck = context.ck;
    final contenido = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 64),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            Expanded(
              flex: 3,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    titulo,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: ck.textPrimary,
                    ),
                  ),
                  Text(
                    detalle,
                    style: TextStyle(fontSize: 14, color: ck.textMuted),
                  ),
                ],
              ),
            ),
            if (trailing != null) ...[
              const SizedBox(width: 12),
              Flexible(
                flex: 2,
                child: Align(alignment: Alignment.centerRight, child: trailing),
              ),
            ],
          ],
        ),
      ),
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: context.mirador.hairline)),
      ),
      child: onTap == null
          ? contenido
          : Semantics(
              button: true,
              child: InkWell(onTap: onTap, child: contenido),
            ),
    );
  }
}

class HoyValor extends StatelessWidget {
  const HoyValor(this.text, {this.color, super.key});

  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      textAlign: TextAlign.end,
      style: TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        color: color ?? context.ck.textPrimary,
      ),
    );
  }
}

class HoyEtiqueta extends StatelessWidget {
  const HoyEtiqueta(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      header: true,
      child: Text(
        text,
        style: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w600,
          color: context.ck.textSecondary,
        ),
      ),
    );
  }
}
