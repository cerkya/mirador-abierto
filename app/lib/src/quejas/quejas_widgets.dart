import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';

import '../ui/mirador_card.dart';
import '../ui/mirador_header.dart' show miradorGutter;
import '../ui/mirador_tokens.dart';

TextStyle quejaTexto(
  BuildContext context, {
  double size = 17,
  FontWeight weight = FontWeight.w400,
  bool secundario = false,
  Color? color,
}) => TextStyle(
  fontSize: size,
  height: 1.35,
  fontWeight: weight,
  color:
      color ?? (secundario ? context.ck.textSecondary : context.ck.textPrimary),
);

class QuejaPagina extends StatelessWidget {
  const QuejaPagina({
    required this.titulo,
    required this.children,
    this.subtitulo,
    this.volver,
    this.onVolver,
    super.key,
  });

  final String titulo;
  final String? subtitulo;
  final String? volver;
  final VoidCallback? onVolver;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.only(bottom: 24),
    children: [
      if (volver != null && onVolver != null)
        QuejaVolver(label: volver!, onPressed: onVolver!),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: miradorGutter),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              header: true,
              child: Text(
                titulo,
                style: quejaTexto(
                  context,
                  size: 26,
                  weight: FontWeight.w700,
                ).copyWith(height: 1.15, letterSpacing: -0.9),
              ),
            ),
            if (subtitulo != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  subtitulo!,
                  style: quejaTexto(context, size: 15, secundario: true),
                ),
              ),
          ],
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      ),
    ],
  );
}

class QuejaVolver extends StatelessWidget {
  const QuejaVolver({required this.label, required this.onPressed, super.key});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.centerLeft,
    child: Padding(
      padding: const EdgeInsets.only(left: 8, top: 4),
      child: TextButton.icon(
        style: TextButton.styleFrom(
          minimumSize: const Size(48, 48),
          foregroundColor: context.mirador.link,
        ),
        onPressed: onPressed,
        icon: const Icon(CkIcons.arrowBack, size: 24),
        label: Text(
          label,
          style: quejaTexto(context, color: context.mirador.link),
        ),
      ),
    ),
  );
}

class QuejaTitulo extends StatelessWidget {
  const QuejaTitulo(this.texto, {super.key});

  final String texto;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 8, 4, 4),
    child: Semantics(
      header: true,
      child: Text(texto, style: quejaTexto(context, weight: FontWeight.w600)),
    ),
  );
}

class QuejaPasos extends StatelessWidget {
  const QuejaPasos({required this.actual, super.key});

  final int actual;

  @override
  Widget build(BuildContext context) {
    final tokens = context.mirador;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 0, 4, 4),
      child: Row(
        children: [
          Expanded(
            child: ExcludeSemantics(
              child: Row(
                children: [
                  for (var i = 1; i <= 3; i++) ...[
                    if (i > 1) const SizedBox(width: 4),
                    Expanded(
                      child: Container(
                        height: 6,
                        decoration: BoxDecoration(
                          color: i <= actual ? tokens.chosen : tokens.soft,
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(width: 10),
          Text(
            'Paso $actual de 3',
            style: quejaTexto(
              context,
              size: 13,
              weight: FontWeight.w600,
              secundario: true,
            ),
          ),
        ],
      ),
    );
  }
}

class QuejaNota extends StatelessWidget {
  const QuejaNota({
    required this.icon,
    required this.tone,
    required this.texto,
    this.titulo,
    this.accion,
    super.key,
  });

  final IconData icon;
  final CkSemantic tone;
  final String texto;
  final String? titulo;
  final Widget? accion;

  @override
  Widget build(BuildContext context) {
    final style = context.ckSemantic(tone);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: style.bg,
        borderRadius: BorderRadius.circular(CkRadius.lg),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: style.label, size: 24),
              const SizedBox(width: 12),
              Expanded(
                child: Text.rich(
                  TextSpan(
                    children: [
                      if (titulo != null)
                        TextSpan(
                          text: '$titulo ',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      TextSpan(text: texto),
                    ],
                  ),
                  style: quejaTexto(context, size: 15),
                ),
              ),
            ],
          ),
          ?accion,
        ],
      ),
    );
  }
}

class QuejaFila extends StatelessWidget {
  const QuejaFila({
    required this.icon,
    required this.titulo,
    required this.onTap,
    this.subtitulo,
    this.divisor = false,
    super.key,
  });

  final IconData icon;
  final String titulo;
  final String? subtitulo;
  final VoidCallback onTap;
  final bool divisor;

  @override
  Widget build(BuildContext context) {
    final tokens = context.mirador;
    return Semantics(
      button: true,
      label: subtitulo == null ? titulo : '$titulo, $subtitulo',
      onTap: onTap,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              QuejaIcono(icon: icon, size: 30),
              const SizedBox(width: 14),
              Expanded(
                child: Container(
                  constraints: const BoxConstraints(minHeight: 56),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    border: divisor
                        ? Border(top: BorderSide(color: tokens.hairline))
                        : null,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(titulo, style: quejaTexto(context)),
                            if (subtitulo != null)
                              Text(
                                subtitulo!,
                                style: quejaTexto(
                                  context,
                                  size: 15,
                                  secundario: true,
                                ),
                              ),
                          ],
                        ),
                      ),
                      Icon(
                        CkIcons.chevronRight,
                        size: 20,
                        color: context.ck.textSecondary,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class QuejaIcono extends StatelessWidget {
  const QuejaIcono({required this.icon, this.size = 40, this.color, super.key});

  final IconData icon;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final tokens = context.mirador;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: tokens.soft,
        border: Border.all(color: tokens.hairline),
      ),
      alignment: Alignment.center,
      child: Icon(icon, size: size * 0.55, color: color ?? tokens.link),
    );
  }
}

class QuejaTarjeta extends StatelessWidget {
  const QuejaTarjeta({required this.child, this.padding, super.key});

  final Widget child;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) => MiradorCard(
    radius: 28,
    padding: padding ?? const EdgeInsets.all(16),
    child: child,
  );
}
