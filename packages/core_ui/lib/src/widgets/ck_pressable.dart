import 'package:flutter/material.dart';

import '../resources/ck_colors.dart';
import '../resources/ck_motion.dart';
import '../resources/ck_scheme.dart';
import '../utils/ck_haptics.dart';

/// Which [CkHaptics] verb a [CkPressable] fires on tap.
enum CkPressHaptic { none, tap, selection }

/// The shared tap surface: ink ripple, a pressed scale of [pressedScale] with
/// a slight darken over [CkMotion.press], an optional [CkHaptics] tick, and a
/// focus ring for keyboard and switch access.
///
/// [CkButton], [CkCard] and [CkChip] are built on it; use it for any other
/// tappable card or list row so every surface answers a press the same way.
/// [decoration] is painted under the ink so the ripple shows on solid fills.
/// Under reduced motion the scale is skipped and the darken is instant. A
/// null [onTap] makes it inert: no press, no haptic, no focus.
class CkPressable extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final BorderRadius borderRadius;
  final Decoration? decoration;

  /// Size limits of the surface, border included.
  final BoxConstraints? constraints;
  final CkPressHaptic haptic;
  final Color? splashColor;
  final Color? highlightColor;
  final WidgetStateProperty<Color?>? overlayColor;
  final FocusNode? focusNode;

  const CkPressable({
    super.key,
    required this.child,
    required this.onTap,
    this.onLongPress,
    this.borderRadius = BorderRadius.zero,
    this.decoration,
    this.constraints,
    this.haptic = CkPressHaptic.none,
    this.splashColor,
    this.highlightColor,
    this.overlayColor,
    this.focusNode,
  });

  /// Scale while a finger is down, from the prototype's `:active` rule.
  static const pressedScale = 0.97;

  /// Opacity of the [CkColors.navy] wash while pressed, the prototype's
  /// `brightness(.94)`.
  static const pressedWash = 0.06;

  /// Colour of the focus ring, 2px outside the surface with a 2px gap.
  static const focusRing = CkColors.blue700;

  /// Key of the focus ring, for tests.
  static const focusRingKey = ValueKey('ckPressableFocusRing');

  @override
  State<CkPressable> createState() => _CkPressableState();
}

class _CkPressableState extends State<CkPressable> {
  bool _pressed = false;
  bool _focused = false;

  @override
  void initState() {
    super.initState();
    FocusManager.instance.addHighlightModeListener(_onHighlightMode);
  }

  @override
  void dispose() {
    FocusManager.instance.removeHighlightModeListener(_onHighlightMode);
    super.dispose();
  }

  void _onHighlightMode(FocusHighlightMode mode) {
    if (_focused && mounted) setState(() {});
  }

  void _setPressed(bool value) {
    if (_pressed != value) setState(() => _pressed = value);
  }

  void _setFocused(bool value) {
    if (_focused != value) setState(() => _focused = value);
  }

  void _handleTap() {
    switch (widget.haptic) {
      case CkPressHaptic.tap:
        CkHaptics.tap();
      case CkPressHaptic.selection:
        CkHaptics.selection();
      case CkPressHaptic.none:
        break;
    }
    widget.onTap!();
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    final pressed = _pressed && enabled;
    final reduceMotion = context.ckReduceMotion;
    final showRing =
        _focused &&
        enabled &&
        FocusManager.instance.highlightMode == FocusHighlightMode.traditional;

    final ink = Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: enabled ? _handleTap : null,
        onLongPress: enabled ? widget.onLongPress : null,
        onHighlightChanged: _setPressed,
        onFocusChange: _setFocused,
        focusNode: widget.focusNode,
        canRequestFocus: enabled,
        borderRadius: widget.borderRadius,
        splashColor: widget.splashColor,
        highlightColor: widget.highlightColor,
        overlayColor: widget.overlayColor,
        child: Padding(
          padding: widget.decoration?.padding ?? EdgeInsets.zero,
          child: widget.child,
        ),
      ),
    );

    final Widget filled = widget.decoration == null
        ? ink
        : TweenAnimationBuilder<Decoration>(
            tween: DecorationTween(end: widget.decoration),
            duration: ckMotion(context, CkMotion.base),
            curve: CkMotion.curve,
            child: ink,
            builder: (context, decoration, child) =>
                DecoratedBox(decoration: decoration, child: child),
          );

    final surface = widget.constraints == null
        ? filled
        : ConstrainedBox(constraints: widget.constraints!, child: filled);

    final washed = TweenAnimationBuilder<double>(
      tween: Tween(end: pressed ? CkPressable.pressedWash : 0),
      duration: ckMotion(context, CkMotion.press),
      curve: CkMotion.standard,
      child: surface,
      builder: (context, wash, child) => DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          color: CkColors.navy.withValues(alpha: wash),
          borderRadius: widget.borderRadius,
        ),
        child: child,
      ),
    );

    return AnimatedScale(
      scale: pressed && !reduceMotion ? CkPressable.pressedScale : 1,
      duration: ckMotion(context, CkMotion.press),
      curve: CkMotion.standard,
      child: Stack(
        clipBehavior: Clip.none,
        fit: StackFit.passthrough,
        children: [
          washed,
          if (showRing)
            Positioned(
              left: -4,
              top: -4,
              right: -4,
              bottom: -4,
              child: IgnorePointer(
                child: DecoratedBox(
                  key: CkPressable.focusRingKey,
                  decoration: BoxDecoration(
                    border: Border.all(color: CkPressable.focusRing, width: 2),
                    borderRadius:
                        widget.borderRadius +
                        const BorderRadius.all(Radius.circular(4)),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
