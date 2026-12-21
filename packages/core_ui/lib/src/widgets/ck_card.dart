import 'package:flutter/material.dart';

import '../resources/ck_radius.dart';
import '../resources/ck_scheme.dart';
import '../resources/ck_shadows.dart';
import 'ck_pressable.dart';

/// The one card surface: theme-aware fill + hairline border + soft resting
/// shadow at [CkRadius.lg]. With [onTap] it is a [CkPressable]: ripple,
/// pressed scale and darken, focus ring.
/// Replaces the divergent hand-rolled card recipes across features.
///
/// [selected] draws a blue accent border + faint tint (list/choice cards).
class CkCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final bool selected;

  /// Override the corner radius (defaults to [CkRadius.lg] = 16). The ripple
  /// and border follow it.
  final double radius;

  const CkCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
    this.selected = false,
    this.radius = CkRadius.lg,
  });

  @override
  Widget build(BuildContext context) {
    final ck = context.ck;
    final borderRadius = BorderRadius.circular(radius);
    final borderColor = selected ? ck.accentBlue : ck.border;
    final content = Padding(padding: padding, child: child);

    final decoration = BoxDecoration(
      color: selected ? ck.accentBlueBg : ck.surface,
      borderRadius: borderRadius,
      border: Border.all(color: borderColor, width: selected ? 1.5 : 1),
      boxShadow: CkShadows.of(context),
    );

    if (onTap == null) {
      return DecoratedBox(decoration: decoration, child: content);
    }
    return CkPressable(
      onTap: onTap,
      borderRadius: borderRadius,
      decoration: decoration,
      child: content,
    );
  }
}
