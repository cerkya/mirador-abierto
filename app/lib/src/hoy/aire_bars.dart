import 'dart:math' as math;

import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';

import '../ui/mirador_tokens.dart';
import 'aire.dart';
import 'hoy_copy.dart';

Color colorDeAire(MiradorTokens tokens, AireCategoria categoria) =>
    switch (categoria) {
      AireCategoria.buena => tokens.statusGreen,
      AireCategoria.aceptable => tokens.statusAmber,
      _ => tokens.statusRed,
    };

String valorDeAire(AireLectura lectura) => lectura.pm25.round().toString();

String _resumen(AireLectura l) =>
    '${valorDeAire(l)}, ${l.categoria.label}, ${medidoA(l.hora)}';

const _tabular = [FontFeature.tabularFigures()];
const _barraMaxima = 44.0;
const _hueco = 4.0;
const _escalaMinima = 60.0;

class AireBars extends StatefulWidget {
  const AireBars({
    required this.lecturas,
    required this.seleccionada,
    required this.onSeleccion,
    this.alto = 120,
    super.key,
  });

  final List<AireLectura> lecturas;
  final int seleccionada;
  final ValueChanged<int> onSeleccion;
  final double alto;

  @override
  State<AireBars> createState() => _AireBarsState();
}

class _AireBarsState extends State<AireBars>
    with SingleTickerProviderStateMixin {
  late final AnimationController _subida = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );
  bool _iniciada = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _subida.value = 1;
    } else if (!_iniciada) {
      _iniciada = true;
      _subida.forward();
    }
  }

  @override
  void dispose() {
    _subida.dispose();
    super.dispose();
  }

  void _elegir(double dx, double ancho) {
    final n = widget.lecturas.length;
    if (n == 0 || ancho <= 0) return;
    final indice = (dx / (ancho / n)).floor().clamp(0, n - 1);
    if (indice != widget.seleccionada) widget.onSeleccion(indice);
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.mirador;
    final lecturas = widget.lecturas;
    final actual = lecturas[widget.seleccionada];
    final n = lecturas.length;
    return Semantics(
      key: const ValueKey('aire-barras'),
      container: true,
      label: 'Aire por hora',
      value: _resumen(actual),
      increasedValue: widget.seleccionada < n - 1
          ? _resumen(lecturas[widget.seleccionada + 1])
          : '',
      decreasedValue: widget.seleccionada > 0
          ? _resumen(lecturas[widget.seleccionada - 1])
          : '',
      onIncrease: widget.seleccionada < n - 1
          ? () => widget.onSeleccion(widget.seleccionada + 1)
          : null,
      onDecrease: widget.seleccionada > 0
          ? () => widget.onSeleccion(widget.seleccionada - 1)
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
            child: SizedBox(
              height: widget.alto,
              width: double.infinity,
              child: AnimatedBuilder(
                animation: _subida,
                builder: (context, _) => CustomPaint(
                  painter: _BarsPainter(
                    lecturas: lecturas,
                    seleccionada: widget.seleccionada,
                    colores: [
                      for (final l in lecturas)
                        colorDeAire(tokens, l.categoria),
                    ],
                    avance: Curves.easeOut.transform(_subida.value),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BarsPainter extends CustomPainter {
  const _BarsPainter({
    required this.lecturas,
    required this.seleccionada,
    required this.colores,
    required this.avance,
  });

  final List<AireLectura> lecturas;
  final int seleccionada;
  final List<Color> colores;
  final double avance;

  @override
  void paint(Canvas canvas, Size size) {
    final n = lecturas.length;
    final escala = math.max(
      _escalaMinima,
      lecturas.map((l) => l.pm25).fold<double>(0, math.max),
    );
    final hueco = math.min(_hueco, size.width / n / 4);
    final casilla = size.width / n;
    final ancho = math.min(casilla - hueco, _barraMaxima);
    for (var i = 0; i < n; i++) {
      final alto =
          math.max(6.0, lecturas[i].pm25 / escala * size.height) *
          (0.15 + 0.85 * avance);
      final izquierda = i * casilla + (casilla - ancho) / 2;
      final elegida = n == 1 || i == seleccionada;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(izquierda, size.height - alto, ancho, alto),
          const Radius.circular(4),
        ),
        Paint()..color = colores[i].withValues(alpha: elegida ? 1 : 0.45),
      );
    }
  }

  @override
  bool shouldRepaint(_BarsPainter old) =>
      old.lecturas != lecturas ||
      old.seleccionada != seleccionada ||
      old.avance != avance ||
      old.colores != colores;
}

class AireLecturaVista extends StatefulWidget {
  const AireLecturaVista({
    required this.lecturas,
    this.encabezado,
    this.alto = 120,
    this.conLeyenda = true,
    super.key,
  });

  final List<AireLectura> lecturas;
  final String? encabezado;
  final double alto;
  final bool conLeyenda;

  @override
  State<AireLecturaVista> createState() => _AireLecturaVistaState();
}

class _AireLecturaVistaState extends State<AireLecturaVista> {
  late int _elegida = widget.lecturas.length - 1;

  @override
  void didUpdateWidget(AireLecturaVista old) {
    super.didUpdateWidget(old);
    if (old.lecturas != widget.lecturas) {
      _elegida = widget.lecturas.length - 1;
    }
  }

  @override
  Widget build(BuildContext context) {
    final ck = context.ck;
    final tokens = context.mirador;
    final actual = widget.lecturas[_elegida];
    final color = colorDeAire(tokens, actual.categoria);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          liveRegion: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (widget.encabezado != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    widget.encabezado!,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: ck.textSecondary,
                    ),
                  ),
                ),
              Text(
                medidoA(actual.hora),
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: ck.textSecondary,
                ),
              ),
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.end,
                spacing: 10,
                children: [
                  Text(
                    valorDeAire(actual),
                    style: TextStyle(
                      fontSize: 72,
                      height: 1.05,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -72 * 0.05,
                      fontFeatures: _tabular,
                      color: ck.textPrimary,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Text(
                      actual.categoria.label,
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w600,
                        color: color,
                      ),
                    ),
                  ),
                ],
              ),
              Text(
                actual.categoria.consejo,
                style: TextStyle(
                  fontSize: 16,
                  height: 1.4,
                  color: ck.textSecondary,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        AireBars(
          lecturas: widget.lecturas,
          seleccionada: _elegida,
          alto: widget.alto,
          onSeleccion: (i) => setState(() => _elegida = i),
        ),
        if (widget.lecturas.length < 2)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              aireSoloUltima,
              style: TextStyle(fontSize: 13, color: ck.textMuted),
            ),
          ),
        if (widget.conLeyenda)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: const AireLeyenda(key: ValueKey('aire-leyenda')),
          ),
      ],
    );
  }
}

class AireLeyenda extends StatelessWidget {
  const AireLeyenda({super.key});

  @override
  Widget build(BuildContext context) {
    final tokens = context.mirador;
    final ck = context.ck;
    final items = [
      (tokens.statusGreen, 'Buena'),
      (tokens.statusAmber, 'Aceptable'),
      (tokens.statusRed, 'Dañina'),
    ];
    return Wrap(
      spacing: 16,
      runSpacing: 8,
      children: [
        for (final (color, texto) in items)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ExcludeSemantics(
                child: Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Text(
                texto,
                style: TextStyle(fontSize: 13, color: ck.textPrimary),
              ),
            ],
          ),
      ],
    );
  }
}
