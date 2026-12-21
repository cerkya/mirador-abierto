import 'dart:math' as math;

import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';

import '../ui/mirador_tokens.dart';
import 'obra.dart';

int? obraTiempoPasado(Obra obra, DateTime ahora) {
  final inicio = DateTime.tryParse(obra.inicio ?? '');
  final fin = DateTime.tryParse(obra.fin ?? '');
  if (inicio == null || fin == null || !fin.isAfter(inicio)) return null;
  final total = fin.difference(inicio).inMinutes;
  final pasado = ahora.difference(inicio).inMinutes;
  return (pasado * 100 / total).clamp(0, 100).round();
}

class ObraProgreso extends StatelessWidget {
  const ObraProgreso({
    required this.titulo,
    required this.porcentajePagado,
    this.tiempoPasado,
    this.etiqueta,
    super.key,
  });

  final String titulo;
  final int porcentajePagado;
  final int? tiempoPasado;
  final String? etiqueta;

  @override
  Widget build(BuildContext context) {
    final ck = context.ck;
    final tokens = context.mirador;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Semantics(
              container: true,
              label: '$porcentajePagado % pagado',
              excludeSemantics: true,
              child: SizedBox(
                key: const ValueKey('obra-ring'),
                width: 82,
                height: 82,
                child: CustomPaint(
                  painter: _RingPainter(
                    fraction: porcentajePagado / 100,
                    color: tokens.chosen,
                    track: tokens.soft,
                  ),
                  child: Center(
                    child: MediaQuery.withClampedTextScaling(
                      maxScaleFactor: 1.1,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '$porcentajePagado%',
                            style: TextStyle(
                              fontSize: 20,
                              height: 1.1,
                              fontWeight: FontWeight.w700,
                              color: ck.textPrimary,
                            ),
                          ),
                          Text(
                            'pagado',
                            style: TextStyle(
                              fontSize: 13,
                              height: 1.1,
                              color: ck.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (etiqueta != null)
                    Container(
                      margin: const EdgeInsets.only(bottom: 6),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: tokens.soft,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        etiqueta!,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: tokens.link,
                        ),
                      ),
                    ),
                  Text(
                    titulo,
                    style: TextStyle(
                      fontSize: 17,
                      height: 1.25,
                      fontWeight: FontWeight.w600,
                      color: ck.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _Barra(
          key: const ValueKey('obra-bar-plata'),
          etiqueta: 'Plata pagada',
          porcentaje: porcentajePagado,
          color: tokens.chosen,
        ),
        if (tiempoPasado case final tiempo?) ...[
          const SizedBox(height: 10),
          _Barra(
            key: const ValueKey('obra-bar-tiempo'),
            etiqueta: 'Tiempo que ha pasado',
            porcentaje: tiempo,
            color: ck.textSecondary,
          ),
        ],
      ],
    );
  }
}

class _Barra extends StatelessWidget {
  const _Barra({
    required this.etiqueta,
    required this.porcentaje,
    required this.color,
    super.key,
  });

  final String etiqueta;
  final int porcentaje;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final ck = context.ck;
    return Semantics(
      container: true,
      label: '$etiqueta $porcentaje %',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  etiqueta,
                  style: TextStyle(fontSize: 15, color: ck.textSecondary),
                ),
              ),
              Text(
                '$porcentaje%',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: ck.textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: SizedBox(
              height: 8,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: ColoredBox(color: context.mirador.soft),
                  ),
                  FractionallySizedBox(
                    widthFactor: porcentaje / 100,
                    heightFactor: 1,
                    child: ColoredBox(color: color),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter({
    required this.fraction,
    required this.color,
    required this.track,
  });

  final double fraction;
  final Color color;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 9.0;
    final rect = Offset.zero & size;
    final arc = rect.deflate(stroke / 2);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(arc, 0, math.pi * 2, false, paint..color = track);
    canvas.drawArc(
      arc,
      -math.pi / 2,
      math.pi * 2 * fraction,
      false,
      paint..color = color,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.fraction != fraction || old.color != color || old.track != track;
}
