import 'package:flutter/material.dart';

import 'ck_scheme.dart';

/// Motion tokens — one place for animation timing so durations stay
/// consistent across the app (dock, toast, sheets, skeletons). Curve is the
/// brand's standard ease-out (decelerate into rest).
abstract final class CkMotion {
  /// Press feedback: the pressed scale and darken of `CkPressable` and
  /// `CkButton`, timed after the prototype's `:active` transition.
  static const press = Duration(milliseconds: 120);

  /// Micro-feedback (taps, small state changes, pressed scale).
  static const fast = Duration(milliseconds: 150);

  /// Standard UI transitions (pill retarget, toggles, list moves).
  static const base = Duration(milliseconds: 220);

  /// Larger/entrance transitions (sheets, panels).
  static const slow = Duration(milliseconds: 350);

  /// Transient-overlay enter (toast slides in).
  static const enter = Duration(milliseconds: 260);

  /// Transient-overlay exit — shorter than [enter] (~65%) so a leaving
  /// element clears quickly and the next one can take the slot.
  static const exit = Duration(milliseconds: 170);

  /// A number counting from its old value to a new one (a price or
  /// amount). Long enough to read as movement, short enough not to delay.
  static const count = Duration(milliseconds: 400);

  /// One full skeleton/loop breath (opacity/glow pulse, reverse-repeating).
  static const pulse = Duration(milliseconds: 900);

  /// The standard easing — decelerate into the end state, no ease-in.
  static const curve = Curves.easeOutCubic;

  /// Emphasized entrance — a touch of overshoot-free acceleration then a long
  /// decelerate, for entrances that should feel weighted (sheets, success).
  /// M3-flavoured emphasized-decelerate.
  static const emphasized = Cubic(0.05, 0.7, 0.1, 1.0);

  /// Quick, settled ease for press feedback and the sheet and dialog rise.
  static const standard = Cubic(0.2, 0, 0, 1);
}

/// Collapses a duration to [Duration.zero] under reduced motion, so callers can
/// write one `AnimatedFoo(duration: ckMotion(context, CkMotion.fast))` line and
/// have it honor accessibility automatically. For repeating loops, gate the
/// `.repeat()` on [BuildContext.ckReduceMotion] directly instead.
Duration ckMotion(BuildContext context, Duration d) =>
    context.ckReduceMotion ? Duration.zero : d;

/// Enter and exit timing for a sheet or dialog route opened from [context]:
/// [CkMotion.base] with [CkMotion.standard], or no animation under reduced
/// motion. Route controllers do not read `disableAnimations` themselves.
AnimationStyle ckRouteAnimation(BuildContext context) => context.ckReduceMotion
    ? AnimationStyle.noAnimation
    : AnimationStyle(
        duration: CkMotion.base,
        reverseDuration: CkMotion.exit,
        curve: CkMotion.standard,
        reverseCurve: CkMotion.standard.flipped,
      );
