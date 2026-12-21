import 'package:flutter/material.dart';

import '../resources/ck_motion.dart';

/// Swaps [child] for a new one with a fade and a small scale morph over
/// [duration] (collapsed to nothing under reduced motion). The incoming child
/// grows from [enterScale], never from nothing, and the outgoing one leaves
/// faster than the incoming one arrives. Give each distinct state its own
/// [ValueKey] so the switch knows when to morph.
class CkIconMorph extends StatelessWidget {
  const CkIconMorph({
    super.key,
    required this.child,
    this.duration = CkMotion.base,
  });

  /// Scale an entering or leaving child sits at while fully transparent.
  static const double enterScale = 0.9;

  final Widget child;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: ckMotion(context, duration),
      reverseDuration: ckMotion(context, duration * 0.6),
      switchInCurve: CkMotion.curve,
      switchOutCurve: CkMotion.curve,
      transitionBuilder: (child, animation) => FadeTransition(
        opacity: animation,
        child: ScaleTransition(
          scale: Tween<double>(begin: enterScale, end: 1).animate(animation),
          child: child,
        ),
      ),
      child: child,
    );
  }
}

/// Cross-fades between text labels inside a slot as wide as the widest of
/// [labels], so swapping [label] never moves its neighbours. Collapses to a
/// plain swap under reduced motion. Text style comes from [style] merged over
/// the ambient [DefaultTextStyle].
class CkLabelMorph extends StatelessWidget {
  const CkLabelMorph({
    super.key,
    required this.label,
    required this.labels,
    this.style,
    this.maxLines = 1,
  });

  /// The label currently shown; must be one of [labels].
  final String label;

  /// Every label this slot can show; the widest sets the slot width.
  final List<String> labels;

  final TextStyle? style;
  final int maxLines;

  double _slotWidth(BuildContext context, TextStyle resolved) {
    final direction = Directionality.of(context);
    final scaler = MediaQuery.textScalerOf(context);
    var widest = 0.0;
    for (final candidate in labels) {
      final painter = TextPainter(
        text: TextSpan(text: candidate, style: resolved),
        textDirection: direction,
        textScaler: scaler,
        maxLines: 1,
      )..layout();
      if (painter.width > widest) widest = painter.width;
      painter.dispose();
    }
    return widest.ceilToDouble();
  }

  @override
  Widget build(BuildContext context) {
    final resolved = DefaultTextStyle.of(context).style.merge(style);
    return SizedBox(
      width: _slotWidth(context, resolved),
      child: AnimatedSwitcher(
        duration: ckMotion(context, CkMotion.fast),
        reverseDuration: ckMotion(context, const Duration(milliseconds: 100)),
        switchInCurve: CkMotion.curve,
        switchOutCurve: CkMotion.curve,
        transitionBuilder: (child, animation) =>
            FadeTransition(opacity: animation, child: child),
        child: Text(
          label,
          key: ValueKey<String>(label),
          textAlign: TextAlign.center,
          maxLines: maxLines,
          overflow: TextOverflow.ellipsis,
          style: style,
        ),
      ),
    );
  }
}
