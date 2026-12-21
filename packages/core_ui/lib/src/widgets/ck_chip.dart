import 'package:flutter/material.dart';

import '../resources/ck_icons.dart';
import '../resources/ck_radius.dart';
import '../resources/ck_scheme.dart';
import '../resources/ck_text_styles.dart';
import 'ck_pressable.dart';

/// Interactive filter/choice chip — the reusable fix for the hand-rolled
/// chips features grow. Guarantees a ≥44dp tap target, theme-aware selected
/// tint (`accentBlueBg` + `accentBlue` foreground) and readable dark states.
/// A selected chip leads with a check, so the state does not rest on colour.
/// A tap fires [CkHaptics.selection] and the [CkPressable] press feedback.
///
/// Static display pills (category/urgency/tag) stay in `feed_primitives`; this
/// is for TAPPABLE selection (filters, segmented options).
class CkChip extends StatelessWidget {
  final String label;
  final IconData? icon;
  final bool selected;
  final VoidCallback? onTap;

  const CkChip({
    super.key,
    required this.label,
    this.icon,
    this.selected = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final ck = context.ck;
    final fg = selected ? ck.accentBlue : ck.textSecondary;
    final radius = BorderRadius.circular(CkRadius.pill);
    final leading = selected ? CkIcons.check : icon;

    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: CkPressable(
        onTap: onTap,
        haptic: CkPressHaptic.selection,
        borderRadius: radius,
        decoration: BoxDecoration(
          color: selected ? ck.accentBlueBg : ck.surface,
          borderRadius: radius,
          border: Border.all(
            color: selected ? ck.accentBlue : ck.controlBorder,
            width: selected ? 1.5 : 1,
          ),
        ),
        constraints: const BoxConstraints(minHeight: 44),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: leading != null ? 12 : 14),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (leading != null) ...[
                Icon(leading, size: 16, color: fg),
                const SizedBox(width: 6),
              ],
              Flexible(
                child: ExcludeSemantics(
                  child: Text(
                    label,
                    style: CkTextStyles.labelSmall.copyWith(
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                      color: fg,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
