import 'package:flutter/material.dart';

import '../ui/mirador_tokens.dart';
import 'dias_habiles.dart';
import 'peticion.dart';

class AvanceDelPlazo {
  const AvanceDelPlazo({required this.hechos, required this.hoy});

  final int hechos;
  final int? hoy;
}

AvanceDelPlazo avanceDelPlazo(DateTime radicacion, DateTime hoy) {
  final plazo = sumarDiasHabiles(radicacion, diasParaResponder);
  final dia = DateTime(hoy.year, hoy.month, hoy.day);
  final hechos = diasHabilesEntre(radicacion, dia).clamp(0, diasParaResponder);
  final enCurso = hechos > 0 && !dia.isAfter(plazo) && esDiaHabil(dia);
  return AvanceDelPlazo(hechos: hechos, hoy: enCurso ? hechos - 1 : null);
}

String avanceSemantica(AvanceDelPlazo avance) {
  final base = 'Van ${avance.hechos} de $diasParaResponder días hábiles';
  return avance.hoy == null ? base : '$base; hoy es el día ${avance.hechos}';
}

class DiasHabilesStrip extends StatefulWidget {
  const DiasHabilesStrip({required this.hechos, this.hoy, super.key});

  final int hechos;
  final int? hoy;

  @override
  State<DiasHabilesStrip> createState() => _DiasHabilesStripState();
}

class _DiasHabilesStripState extends State<DiasHabilesStrip>
    with TickerProviderStateMixin {
  static const _llenado = Duration(milliseconds: 1400);
  static const _pulso = Duration(seconds: 2);
  static const _pulsos = 3;

  late final AnimationController _fill = AnimationController(
    vsync: this,
    duration: _llenado,
  );
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: _pulso,
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      _fill.value = 1;
      return;
    }
    _fill.forward();
    if (widget.hoy != null) _pulse.repeat(count: _pulsos);
  }

  @override
  void dispose() {
    _fill.dispose();
    _pulse.dispose();
    super.dispose();
  }

  Color _target(MiradorTokens tokens, int k) {
    if (k == widget.hoy) return tokens.link;
    if (k < widget.hechos) return tokens.chosen;
    return tokens.hairline;
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.mirador;
    final avance = AvanceDelPlazo(hechos: widget.hechos, hoy: widget.hoy);
    return Semantics(
      container: true,
      image: true,
      label: avanceSemantica(avance),
      child: ExcludeSemantics(
        child: AnimatedBuilder(
          animation: Listenable.merge([_fill, _pulse]),
          builder: (context, _) => Row(
            children: [
              for (var k = 0; k < diasParaResponder; k++) ...[
                if (k > 0) const SizedBox(width: 4),
                Expanded(child: _celda(tokens, k)),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _celda(MiradorTokens tokens, int k) {
    final inicio = k * 0.04;
    final t = Curves.easeOutCubic.transform(
      ((_fill.value - inicio) / 0.4).clamp(0.0, 1.0),
    );
    final color = Color.lerp(tokens.hairline, _target(tokens, k), t)!;
    final pulsa = k == widget.hoy && _pulse.isAnimating;
    final onda = pulsa ? Curves.easeOut.transform(_pulse.value) : 0.0;
    return DecoratedBox(
      key: ValueKey('celda-$k'),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(6),
        boxShadow: pulsa
            ? [
                BoxShadow(
                  color: tokens.link.withValues(alpha: 0.5 * (1 - onda)),
                  spreadRadius: 7 * onda,
                ),
              ]
            : null,
      ),
      child: const SizedBox(height: 36),
    );
  }
}
