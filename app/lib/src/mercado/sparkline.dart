import 'dart:ui' show PathMetric;

import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';

import '../ui/mirador_tokens.dart';

const _rango = 0.15;
const _alto = 200.0;
const _arriba = 16.0;
const _abajo = 14.0;
const _margen = 6.0;

/// Heights from 0 (bottom) to 1 (top) for [valores], on a fixed scale of plus
/// or minus 15 percent around the middle of the series, so small moves never
/// look dramatic. A series that moves further widens the scale to fit.
List<double> chartLevels(List<num> valores) {
  if (valores.length < 2) return const [];
  final minimo = valores.reduce((a, b) => a < b ? a : b);
  final maximo = valores.reduce((a, b) => a > b ? a : b);
  final medio = (minimo + maximo) / 2;
  if (medio <= 0) return const [];
  final fijo = medio * _rango;
  final mitad = (maximo - minimo) / 2 > fijo
      ? (maximo - minimo) / 2 * 1.1
      : fijo;
  return [for (final v in valores) ((v - (medio - mitad)) / (2 * mitad))];
}

/// The weekly price line of one product, drawn large. A tap or a horizontal
/// drag picks the week and reports it through [onElegir].
class PrecioChart extends StatefulWidget {
  const PrecioChart({
    required this.valores,
    required this.indice,
    required this.onElegir,
    required this.descripcion,
    super.key,
  });

  final List<num> valores;
  final int indice;
  final ValueChanged<int> onElegir;
  final String descripcion;

  @override
  State<PrecioChart> createState() => _PrecioChartState();
}

class _PrecioChartState extends State<PrecioChart>
    with SingleTickerProviderStateMixin {
  late final AnimationController _dibujo = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );
  bool _arrancado = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_arrancado) return;
    _arrancado = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      _dibujo.value = 1;
    } else {
      _dibujo.forward();
    }
  }

  @override
  void dispose() {
    _dibujo.dispose();
    super.dispose();
  }

  void _elegir(double dx, double ancho) {
    final n = widget.valores.length;
    final util = ancho - 2 * _margen;
    if (util <= 0) return;
    final i = (((dx - _margen) / util) * (n - 1)).round().clamp(0, n - 1);
    widget.onElegir(i);
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.mirador;
    final niveles = chartLevels(widget.valores);
    if (niveles.isEmpty) return const SizedBox.shrink();
    final ultimo = widget.valores.length - 1;
    return Semantics(
      label: widget.descripcion,
      slider: true,
      onIncrease: widget.indice < ultimo
          ? () => widget.onElegir(widget.indice + 1)
          : null,
      onDecrease: widget.indice > 0
          ? () => widget.onElegir(widget.indice - 1)
          : null,
      child: ExcludeSemantics(
        child: LayoutBuilder(
          builder: (context, caja) => GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (d) => _elegir(d.localPosition.dx, caja.maxWidth),
            onHorizontalDragStart: (d) =>
                _elegir(d.localPosition.dx, caja.maxWidth),
            onHorizontalDragUpdate: (d) =>
                _elegir(d.localPosition.dx, caja.maxWidth),
            child: AnimatedBuilder(
              animation: _dibujo,
              builder: (context, _) => CustomPaint(
                key: const ValueKey('precio-chart'),
                size: Size(caja.maxWidth, _alto),
                painter: _ChartPainter(
                  niveles: niveles,
                  indice: widget.indice,
                  progreso: Curves.easeOutCubic.transform(_dibujo.value),
                  linea: context.ck.textPrimary,
                  acento: tokens.link,
                  base: tokens.hairline,
                  fondo: context.ck.surface,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ChartPainter extends CustomPainter {
  _ChartPainter({
    required this.niveles,
    required this.indice,
    required this.progreso,
    required this.linea,
    required this.acento,
    required this.base,
    required this.fondo,
  });

  final List<double> niveles;
  final int indice;
  final double progreso;
  final Color linea;
  final Color acento;
  final Color base;
  final Color fondo;

  Offset _punto(int i, Size size) => Offset(
    _margen + i * (size.width - 2 * _margen) / (niveles.length - 1),
    _arriba + (1 - niveles[i]) * (size.height - _arriba - _abajo),
  );

  @override
  void paint(Canvas canvas, Size size) {
    final suelo = size.height - _abajo;
    canvas.drawLine(
      Offset(0, suelo),
      Offset(size.width, suelo),
      Paint()
        ..color = base
        ..strokeWidth = 1,
    );
    final camino = Path()..moveTo(_punto(0, size).dx, _punto(0, size).dy);
    for (var i = 1; i < niveles.length; i++) {
      final p = _punto(i, size);
      camino.lineTo(p.dx, p.dy);
    }
    final area = Path.from(camino)
      ..lineTo(_punto(niveles.length - 1, size).dx, suelo)
      ..lineTo(_punto(0, size).dx, suelo)
      ..close();
    canvas.drawPath(
      area,
      Paint()..color = acento.withValues(alpha: 0.08 * progreso),
    );
    final trazo = Paint()
      ..color = linea
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final PathMetric metrica = camino.computeMetrics().first;
    canvas.drawPath(metrica.extractPath(0, metrica.length * progreso), trazo);

    final marca = _punto(indice, size);
    final guia = Paint()
      ..color = acento
      ..strokeWidth = 1.5;
    for (var y = 0.0; y < suelo; y += 7) {
      canvas.drawLine(
        Offset(marca.dx, y),
        Offset(marca.dx, (y + 3).clamp(0, suelo)),
        guia,
      );
    }
    canvas.drawCircle(marca, 7, Paint()..color = fondo);
    canvas.drawCircle(
      marca,
      7,
      Paint()
        ..color = acento
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );
  }

  @override
  bool shouldRepaint(_ChartPainter old) =>
      old.indice != indice ||
      old.progreso != progreso ||
      old.niveles != niveles ||
      old.linea != linea ||
      old.acento != acento;
}
