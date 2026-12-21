import 'package:flutter/material.dart';

import '../resources/ck_colors.dart';
import '../resources/ck_icons.dart';
import '../resources/ck_motion.dart';
import '../resources/ck_radius.dart';
import '../resources/ck_scheme.dart';
import '../resources/ck_text_styles.dart';
import '../utils/ck_haptics.dart';
import 'ck_icon_morph.dart';
import 'ck_pressable.dart';

enum CkButtonVariant { primary, secondary, ghost, navy, danger }

enum CkButtonSize { lg, md, sm }

/// Design-system Button (`components/core/Button.jsx`):
/// primary = solid deep blue (`blue700`) with white text, no gradient/glow;
/// secondary = white + 1.5px border; ghost = blue text;
/// navy = solid navy; danger = error tint.
///
/// Feedback: the [CkPressable] press (scale 0.97 and a slight darken over
/// [CkMotion.press], reduce-motion aware, focus ring), a visible white ripple
/// on the solid fills, and a [CkHaptics.tap] on the primary variant. Disabled = a flat gray fill (not a washed [Opacity]).
class CkButton extends StatefulWidget {
  final String label;
  final VoidCallback? onPressed;
  final CkButtonVariant variant;
  final CkButtonSize size;
  final bool fullWidth;
  final IconData? icon;

  /// Custom leading content (e.g. the Google G mark); wins over [icon].
  final Widget? leading;

  /// While true the button is disabled and shows a spinner in place of the
  /// leading icon. Callers keep their own label swap (e.g. "Enviando…").
  final bool loading;

  /// Shows success: the spinner morphs into a check over [CkMotion.base] while
  /// the fill and label colors follow, with the label and width unchanged. Fires
  /// [CkHaptics.confirm] once when it turns true, and taps are ignored while it
  /// holds the normal fill. Set it after a resolved outcome and let
  /// the caller pop after the morph. Wins over [loading].
  final bool done;

  /// Quiet look (sunken fill, muted text) while staying fully tappable —
  /// for a CTA that still wants to explain what is missing on tap (the
  /// disabled look without the dead control).
  final bool muted;

  /// Replaces the visible label text, for example with a rolling amount.
  /// [label] still names the button for screen readers.
  final Widget? labelChild;

  const CkButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = CkButtonVariant.primary,
    this.size = CkButtonSize.lg,
    this.fullWidth = false,
    this.icon,
    this.leading,
    this.loading = false,
    this.done = false,
    this.muted = false,
    this.labelChild,
  });

  @override
  State<CkButton> createState() => _CkButtonState();
}

class _CkButtonState extends State<CkButton> {
  @override
  void didUpdateWidget(CkButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.done && !oldWidget.done) CkHaptics.confirm();
  }

  double get _height => switch (widget.size) {
    CkButtonSize.lg => 52,
    CkButtonSize.md => 44,
    CkButtonSize.sm => 36,
  };

  double get _fontSize => switch (widget.size) {
    CkButtonSize.lg => 16,
    CkButtonSize.md => 14,
    CkButtonSize.sm => 13,
  };

  double get _hPadding => switch (widget.size) {
    CkButtonSize.lg => 24,
    CkButtonSize.md => 20,
    CkButtonSize.sm => 14,
  };

  @override
  Widget build(BuildContext context) {
    final ck = context.ck;
    final inert = widget.loading || widget.done;
    final disabled = widget.onPressed == null || inert;
    final flat = widget.onPressed == null || widget.loading || widget.muted;
    final effectiveOnPressed = inert ? null : widget.onPressed;
    final radius = BorderRadius.circular(CkRadius.pill);

    final (
      Color foreground,
      Color background,
      Gradient? gradient,
      BoxBorder? border,
      List<BoxShadow>? shadow,
      // Whether the ripple is white (needs to read over a dark fill).
      bool lightRipple,
    ) = switch (widget.variant) {
      CkButtonVariant.primary => (
        Colors.white,
        CkColors.blue700,
        null,
        null,
        null,
        true,
      ),
      CkButtonVariant.secondary => (
        ck.textPrimary,
        ck.surface,
        null,
        Border.all(color: ck.controlBorder, width: 1.5),
        null,
        false,
      ),
      CkButtonVariant.ghost => (
        ck.accentBlue,
        Colors.transparent,
        null,
        null,
        null,
        false,
      ),
      CkButtonVariant.navy => (
        Colors.white,
        CkColors.navy,
        null,
        null,
        null,
        true,
      ),
      CkButtonVariant.danger => (
        ck.accentError,
        ck.errorBg,
        null,
        null,
        null,
        false,
      ),
    };

    // Disabled: flat gray fill + muted text, not a washed Opacity (B.2). The
    // solid fills collapse to a neutral disabled surface.
    final effFg = flat ? ck.textMuted : foreground;
    final effBg = flat
        ? (widget.variant == CkButtonVariant.ghost
              ? Colors.transparent
              : ck.surfaceSunken)
        : background;
    final effGradient = flat ? null : gradient;
    final effShadow = flat ? null : shadow;
    final effBorder = flat && border != null
        ? Border.all(color: ck.border, width: 1.5)
        : border;

    final child = Row(
      mainAxisSize: widget.fullWidth ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (inert) ...[
          SizedBox.square(
            dimension: _fontSize + 4,
            child: CkIconMorph(
              child: widget.done
                  ? Icon(
                      CkIcons.check,
                      key: const ValueKey('done'),
                      size: _fontSize + 4,
                      color: effFg,
                    )
                  : Center(
                      key: const ValueKey('loading'),
                      child: SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor: AlwaysStoppedAnimation<Color>(effFg),
                        ),
                      ),
                    ),
            ),
          ),
          const SizedBox(width: 8),
        ] else if (widget.leading != null) ...[
          IconTheme(
            data: IconThemeData(color: effFg, size: _fontSize + 4),
            child: widget.leading!,
          ),
          const SizedBox(width: 8),
        ] else if (widget.icon != null) ...[
          Icon(widget.icon, size: _fontSize + 4, color: effFg),
          const SizedBox(width: 8),
        ],
        Flexible(
          // The wrapping Semantics already carries `label`, and a Text's own
          // semantics MERGE with it rather than replace — a screen reader then
          // announces the button twice ("Publicar, Publicar"). Excluding just
          // this Text fixes that while leaving the button's tap action intact;
          // `excludeSemantics: true` on the outer Semantics would also swallow
          // the action and leave the button focusable but NOT activatable.
          child: ExcludeSemantics(
            child: TweenAnimationBuilder<Color?>(
              tween: ColorTween(end: effFg),
              duration: ckMotion(context, CkMotion.base),
              curve: CkMotion.curve,
              builder: (context, color, _) {
                final style = CkTextStyles.labelLarge.copyWith(
                  fontSize: _fontSize,
                  color: color,
                );
                return widget.labelChild != null
                    ? DefaultTextStyle(
                        textAlign: TextAlign.center,
                        style: style,
                        child: widget.labelChild!,
                      )
                    : Text(
                        widget.label,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: style,
                      );
              },
            ),
          ),
        ),
      ],
    );

    final pressable = CkPressable(
      onTap: effectiveOnPressed,
      haptic: widget.variant == CkButtonVariant.primary
          ? CkPressHaptic.tap
          : CkPressHaptic.none,
      borderRadius: radius,
      decoration: BoxDecoration(
        color: effBg,
        gradient: effGradient,
        border: effBorder,
        borderRadius: radius,
        boxShadow: effShadow,
      ),
      splashColor: lightRipple ? Colors.white24 : null,
      highlightColor: lightRipple ? Colors.white10 : null,
      overlayColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.focused) ||
            states.contains(WidgetState.hovered)) {
          return (lightRipple ? Colors.white : ck.accentBlue).withValues(
            alpha: 0.08,
          );
        }
        return null;
      }),
      constraints: BoxConstraints(minHeight: _height),
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: _hPadding, vertical: 8),
        child: child,
      ),
    );

    final scaled = widget.fullWidth
        ? SizedBox(width: double.infinity, child: pressable)
        : pressable;

    // Guarantee a >=48dp tap target even when the visual height is 44/36 —
    // the pill stays its design height, the hit area grows around it.
    return Semantics(
      button: true,
      enabled: !disabled,
      label: widget.label,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        // `heightFactor: 1` is LOAD-BEARING, not cosmetic. `Align` shrink-wraps
        // an axis only when a factor is given OR the incoming constraint on
        // that axis is unbounded. `Scaffold.bottomNavigationBar`, a bare `Row`
        // (which forwards its own max height to the cross axis) and a
        // `Stack`/`Center` all hand down a LOOSE-but-BOUNDED height — without
        // the factor the button swallowed all of it (measured: a 588px bottom
        // bar over a 0px body). The `minHeight: 48` above still applies after
        // the shrink-wrap, so the tap target is unchanged, and a TIGHT height
        // still wins because `constrain()` runs last.
        child: Center(
          widthFactor: widget.fullWidth ? null : 1,
          heightFactor: 1,
          child: scaled,
        ),
      ),
    );
  }
}
