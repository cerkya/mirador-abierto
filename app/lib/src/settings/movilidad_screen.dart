import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../ui/mirador_tokens.dart';
import 'settings.dart';
import 'settings_cubit.dart';

const movilidadTitulo = '¿Cómo te mueves por la ciudad?';
const movilidadSubtitulo =
    'Elige todas las que uses. Mirador te muestra solo lo que te sirve.';
const movilidadListo = 'Listo, ver mi día';
const letraGrandeTitulo = 'Letra grande';
const letraGrandeSubtitulo = 'Más fácil de leer';

Future<void> abrirMovilidad(BuildContext context) => Navigator.of(
  context,
).push(MaterialPageRoute<void>(builder: (_) => const MovilidadScreen()));

class MovilidadScreen extends StatefulWidget {
  const MovilidadScreen({super.key});

  @override
  State<MovilidadScreen> createState() => _MovilidadScreenState();
}

class _MovilidadScreenState extends State<MovilidadScreen> {
  late Set<Movilidad> _elegidas = {
    ...context.read<SettingsCubit>().state.movilidad ?? {Movilidad.bus},
  };

  void _toggle(Movilidad how) => setState(() {
    _elegidas = {
      for (final m in Movilidad.values)
        if (m == how ? !_elegidas.contains(m) : _elegidas.contains(m)) m,
    };
  });

  Future<void> _listo() async {
    final navigator = Navigator.of(context);
    await context.read<SettingsCubit>().setMovilidad(_elegidas);
    if (navigator.canPop()) navigator.pop();
  }

  void _letraGrande(bool on) => context.read<SettingsCubit>().setTextSize(
    on ? TextSize.large : TextSize.normal,
  );

  @override
  Widget build(BuildContext context) {
    final ck = context.ck;
    final tokens = context.mirador;
    final letra = context.select<SettingsCubit, bool>(
      (c) => c.state.textSize.index >= TextSize.large.index,
    );
    return Scaffold(
      body: SafeArea(
        child: CustomScrollView(
          key: const ValueKey('screen-movilidad'),
          slivers: [
            SliverFillRemaining(
              hasScrollBody: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 40, 24, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const _Marca(),
                    const SizedBox(height: 20),
                    Semantics(
                      header: true,
                      child: Text(
                        movilidadTitulo,
                        style: TextStyle(
                          fontSize: 34,
                          height: 1.08,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -34 * 0.03,
                          color: ck.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      movilidadSubtitulo,
                      style: TextStyle(
                        fontSize: 17,
                        height: 1.45,
                        color: ck.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 24),
                    Semantics(
                      container: true,
                      label: 'Formas de moverse',
                      child: Column(
                        children: [
                          for (
                            var i = 0;
                            i < Movilidad.values.length;
                            i += 2
                          ) ...[
                            if (i > 0) const SizedBox(height: 10),
                            IntrinsicHeight(
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  for (var k = i; k < i + 2; k++) ...[
                                    if (k > i) const SizedBox(width: 10),
                                    Expanded(
                                      child: k < Movilidad.values.length
                                          ? _Modo(
                                              how: Movilidad.values[k],
                                              on: _elegidas.contains(
                                                Movilidad.values[k],
                                              ),
                                              onTap: () =>
                                                  _toggle(Movilidad.values[k]),
                                            )
                                          : const SizedBox.shrink(),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    MergeSemantics(
                      child: Material(
                        color: ck.bg,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                          side: BorderSide(color: tokens.hairline),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () => _letraGrande(!letra),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(minHeight: 56),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 8,
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          letraGrandeTitulo,
                                          style: TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.w600,
                                            color: ck.textPrimary,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          letraGrandeSubtitulo,
                                          style: TextStyle(
                                            fontSize: 13.6,
                                            color: ck.textMuted,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  CkSwitch(
                                    value: letra,
                                    onChanged: _letraGrande,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 28),
                    const Spacer(),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(56),
                      ),
                      onPressed: _listo,
                      child: const Text(movilidadListo),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Marca extends StatelessWidget {
  const _Marca();

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Image.asset('assets/mirador_logo.png', width: 44, height: 44),
    ),
  );
}

class _Modo extends StatelessWidget {
  const _Modo({required this.how, required this.on, required this.onTap});

  final Movilidad how;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ck = context.ck;
    final tokens = context.mirador;
    final fg = on ? tokens.onChosen : ck.textPrimary;
    final sub = on ? tokens.onChosen.withValues(alpha: 0.78) : ck.textMuted;
    return Semantics(
      button: true,
      toggled: on,
      label: '${how.label}. ${how.sublabel}',
      onTap: onTap,
      excludeSemantics: true,
      child: Material(
        color: on ? tokens.chosen : ck.bg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: on ? tokens.chosen : tokens.hairline),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 104),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CustomPaint(
                    size: const Size.square(28),
                    painter: MovilidadIconPainter(how, fg),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    how.label,
                    style: TextStyle(
                      fontSize: 16.8,
                      fontWeight: FontWeight.w600,
                      color: fg,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    how.sublabel,
                    style: TextStyle(fontSize: 13.6, color: sub),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class MovilidadIconPainter extends CustomPainter {
  const MovilidadIconPainter(this.how, this.color);

  final Movilidad how;
  final Color color;

  static const double _box = 24;

  Path _path() {
    final p = Path();
    void line(List<double> pts) {
      p.moveTo(pts[0], pts[1]);
      for (var i = 2; i < pts.length; i += 2) {
        p.lineTo(pts[i], pts[i + 1]);
      }
    }

    void circle(double x, double y, double r) =>
        p.addOval(Rect.fromCircle(center: Offset(x, y), radius: r));

    switch (how) {
      case Movilidad.bus:
        p
          ..moveTo(7, 3)
          ..lineTo(17, 3)
          ..arcToPoint(const Offset(19, 5), radius: const Radius.circular(2))
          ..lineTo(19, 16)
          ..lineTo(5, 16)
          ..lineTo(5, 5)
          ..arcToPoint(const Offset(7, 3), radius: const Radius.circular(2))
          ..close();
        line([5, 11, 19, 11]);
        line([8, 19, 8, 16]);
        line([16, 19, 16, 16]);
      case Movilidad.carro:
        line([4, 16, 4, 12, 6, 7, 18, 7, 20, 12, 20, 16]);
        p.close();
        line([4, 12, 20, 12]);
        for (final x in [7.5, 16.5]) {
          p
            ..moveTo(x, 19)
            ..arcToPoint(
              Offset(x, 16),
              radius: const Radius.circular(1.5),
              clockwise: false,
            );
        }
      case Movilidad.moto:
        circle(6, 16, 3);
        circle(18, 16, 3);
        line([6, 16, 10, 10, 15, 10, 18, 16]);
        line([10, 10, 9, 7, 7, 7]);
      case Movilidad.bici:
        circle(6, 15.5, 3.5);
        circle(18, 15.5, 3.5);
        line([6, 15.5, 10, 9, 16, 9, 18, 15.5]);
        line([10, 9, 8.5, 6, 7, 6]);
        line([16, 9, 10, 15.5]);
      case Movilidad.pie:
        circle(13, 4.2, 1.8);
        line([10, 21, 12, 15, 15, 18, 15, 21]);
        line([12, 15, 13, 9, 16, 12, 19, 12]);
        line([13, 9, 9, 11, 8, 14]);
    }
    return p;
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / _box);
    canvas.drawPath(
      _path(),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.7
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(MovilidadIconPainter old) =>
      old.how != how || old.color != color;
}
