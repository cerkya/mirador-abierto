import 'package:flutter/material.dart';

import 'ck_colors.dart';
import 'ck_icons.dart';
import 'ck_scheme.dart';

/// The semantic statuses (the first four are notification tones; `neutral` and
/// `muted` complete the six status-pill tones) of the brand palette. Each one pairs a strong
/// accent (icon, rail, label) with a soft, THEME-AWARE background — the
/// `success/warning/error/info` + `-bg` pairs from `tokens/colors.css`.
///
/// This is the single vocabulary every notification surface speaks: transient
/// toasts (`showCkToast`), foreground push banners (`showCkBanner`) and the
/// Avisos inbox all resolve their colors through [CkSemanticContext.ckSemantic],
/// so the same event never reads green in one place and gray in another.
enum CkSemantic {
  /// Neutral notice — nothing happened to the user's money, job or account.
  info,

  /// Something the user wanted LANDED (assigned, paid, approved, confirmed).
  success,

  /// Attention, not failure: expiring, pending review, changes requested.
  warning,

  /// A failure or a loss: rejected, declined, cancelled, disputed.
  error,

  /// Waiting on the other person (status pills). Sunken surface, primary text.
  neutral,

  /// Cancelled or expired (status pills). Transparent, secondary text.
  muted,
}

/// The toast's kind IS a semantic status. Kept as an alias so the ~100
/// `showCkToast(kind: CkToastKind.success)` call sites keep reading naturally
/// while there is only ONE enum to extend (and no chance of the two drifting).
typedef CkToastKind = CkSemantic;

/// Colors + default icon resolved for a [CkSemantic] on the ACTIVE theme.
@immutable
class CkSemanticStyle {
  /// Icons, rails, dots, fills — anything that is not small text.
  final Color accent;

  /// The soft, theme-aware background this status paints on.
  final Color bg;

  /// Small TEXT (<18px) on [bg]. Darker than [accent] in light mode so a 13px
  /// «Ver» label still clears WCAG AA; identical to [accent] in dark mode,
  /// where the accent is already the lightened variant.
  final Color label;

  /// The status's default icon, used when a caller has nothing more specific.
  final IconData icon;

  const CkSemanticStyle({
    required this.accent,
    required this.bg,
    required this.label,
    required this.icon,
  });

  /// Hairline for a tinted panel: the accent, dialled back so the surface reads
  /// as a tint and not as an outlined chip.
  Color get border => accent.withValues(alpha: 0.35);

  /// Plate behind an action label sitting on [bg] — the label's own color at
  /// low alpha, so it reads as a button without introducing a fifth color.
  Color get actionPlate => label.withValues(alpha: 0.12);
}

/// `context.ckSemantic(CkSemantic.warning)` — the status's colors for the theme
/// in force. Reads brightness (not a scheme field) for the small-text tone
/// because dark mode needs no darkening: `accentSuccess`/`accentWarning`/
/// `accentError` are already the lightened variants there.
extension CkSemanticContext on BuildContext {
  CkSemanticStyle ckSemantic(CkSemantic status) {
    final scheme = ck;
    final isDark = Theme.of(this).brightness == Brightness.dark;
    return switch (status) {
      CkSemantic.info => CkSemanticStyle(
        accent: scheme.accentBlue,
        bg: scheme.infoBg,
        label: scheme.accentBlue,
        icon: CkIcons.info,
      ),
      CkSemantic.success => CkSemanticStyle(
        accent: scheme.accentSuccess,
        bg: scheme.successBg,
        label: isDark ? scheme.accentSuccess : CkColors.success700,
        icon: CkIcons.checkCircle,
      ),
      CkSemantic.warning => CkSemanticStyle(
        accent: scheme.accentWarning,
        bg: scheme.warningBg,
        // `warning` (#B45309) already clears AA on `warningBg` — no darker twin.
        label: scheme.accentWarning,
        icon: CkIcons.warning,
      ),
      CkSemantic.error => CkSemanticStyle(
        accent: scheme.accentError,
        bg: scheme.errorBg,
        label: isDark ? scheme.accentError : CkColors.error700,
        icon: CkIcons.error,
      ),
      CkSemantic.neutral => CkSemanticStyle(
        accent: scheme.textSecondary,
        bg: scheme.surfaceSunken,
        label: scheme.textPrimary,
        icon: CkIcons.info,
      ),
      CkSemantic.muted => CkSemanticStyle(
        accent: scheme.textMuted,
        bg: Colors.transparent,
        label: scheme.textSecondary,
        icon: CkIcons.info,
      ),
    };
  }
}
