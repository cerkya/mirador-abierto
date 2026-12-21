import 'package:flutter/material.dart';

import 'ck_fonts.dart';

/// The Cerkya type scale — one place that resolves `fontFamily` + `package`
/// so screens never hand-build a `TextStyle` with the wrong family/package
/// (the #1 source of the "hundreds of ad-hoc TextStyles / 16 sizes" drift).
///
/// Roles map onto Material 3's `TextTheme` (wired in `CkTheme.textTheme`) so
/// widgets can also read `Theme.of(context).textTheme.titleLarge` etc.
///
/// Family split (per brand): **Poppins** ([CkFonts.display]) for the display /
/// hero-number moments (page heads, wallet balance, price in detail); **Plus
/// Jakarta Sans** ([CkFonts.sans]) for everything else (headline↓).
///
/// Tracking: headings ≥17px at w700 get slightly negative letterSpacing
/// (−0.2…−0.4) so they don't look loose; [overline] (status chips only) gets +0.6.
/// Colors are intentionally omitted — callers apply `context.ck.textPrimary`
/// (or an accent) via `.copyWith(color: …)` so the scale stays theme-neutral.
abstract final class CkTextStyles {
  // Poppins — display / hero numbers. Resolve family+package once.
  static const TextStyle _display = TextStyle(
    fontFamily: CkFonts.display,
    package: CkFonts.package,
  );

  // Plus Jakarta Sans — product UI.
  static const TextStyle _sans = TextStyle(
    fontFamily: CkFonts.sans,
    package: CkFonts.package,
  );

  // ---- Display (Poppins) — the biggest brand moments. -----------------------

  /// 34/40 w700, tight tracking. Splash / onboarding hero, empty-state hero.
  static final TextStyle displayLarge = _display.copyWith(
    fontSize: 34,
    height: 40 / 34,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.4,
  );

  /// 28/34 w700. Page heads, wallet balance.
  static final TextStyle displayMedium = _display.copyWith(
    fontSize: 28,
    height: 34 / 28,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.3,
  );

  /// 22/28 w700. Section hero / detail price (Poppins), PIN numerals scale.
  static final TextStyle displaySmall = _display.copyWith(
    fontSize: 22,
    height: 28 / 22,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.2,
  );

  // ---- Headline (Plus Jakarta, w700) ----------------------------------------

  /// 22/28 w700. Screen titles, sheet titles.
  static final TextStyle headlineLarge = _sans.copyWith(
    fontSize: 22,
    height: 28 / 22,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.3,
  );

  /// 20/26 w700. Card headers, dialog titles.
  static final TextStyle headlineMedium = _sans.copyWith(
    fontSize: 20,
    height: 26 / 20,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.2,
  );

  /// 18/24 w700. Sub-section heads.
  static final TextStyle headlineSmall = _sans.copyWith(
    fontSize: 18,
    height: 24 / 18,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.2,
  );

  // ---- Title (Plus Jakarta, w600/w700) --------------------------------------

  /// 17/22 w700. Empty-state titles, list group heads.
  static final TextStyle titleLarge = _sans.copyWith(
    fontSize: 17,
    height: 22 / 17,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.2,
  );

  /// 16/22 w600. Row titles, prominent labels.
  static final TextStyle titleMedium = _sans.copyWith(
    fontSize: 16,
    height: 22 / 16,
    fontWeight: FontWeight.w600,
  );

  /// 14/20 w600. Compact row titles.
  static final TextStyle titleSmall = _sans.copyWith(
    fontSize: 14,
    height: 20 / 14,
    fontWeight: FontWeight.w600,
  );

  // ---- Body (Plus Jakarta, w400/w500) ---------------------------------------

  /// 16/24 w400. Primary reading text.
  static final TextStyle bodyLarge = _sans.copyWith(
    fontSize: 16,
    height: 24 / 16,
    fontWeight: FontWeight.w400,
  );

  /// 14/20 w400. Standard body / descriptions.
  static final TextStyle bodyMedium = _sans.copyWith(
    fontSize: 14,
    height: 20 / 14,
    fontWeight: FontWeight.w400,
  );

  /// 13/18 w400. Dense secondary text.
  static final TextStyle bodySmall = _sans.copyWith(
    fontSize: 13,
    height: 18 / 13,
    fontWeight: FontWeight.w400,
  );

  // ---- Label (Plus Jakarta, w600) — buttons, chips, field labels. -----------

  /// 16/20 w600. Button label (lg).
  static final TextStyle labelLarge = _sans.copyWith(
    fontSize: 16,
    height: 20 / 16,
    fontWeight: FontWeight.w600,
  );

  /// 14/18 w600. Button label (md), chips.
  static final TextStyle labelMedium = _sans.copyWith(
    fontSize: 14,
    height: 18 / 14,
    fontWeight: FontWeight.w600,
  );

  /// 13/16 w600. Field labels, small buttons, pills.
  static final TextStyle labelSmall = _sans.copyWith(
    fontSize: 13,
    height: 16 / 13,
    fontWeight: FontWeight.w600,
  );

  // ---- Caption / Overline ----------------------------------------------------

  /// 12/16 w500. Timestamps, helper captions, counts.
  static final TextStyle caption = _sans.copyWith(
    fontSize: 12,
    height: 16 / 12,
    fontWeight: FontWeight.w500,
  );

  /// 14/18 w600, no tracking, sentence case. Section and group labels
  /// ("Saldo a favor"); apply `context.ck.textSecondary`. Never upper-case the
  /// text; use [overline] only for status chips.
  static final TextStyle sectionLabel = labelMedium.copyWith(letterSpacing: 0);

  /// 10/14 w700, +0.6 tracking, upper-case intent. Status chips and tag pills
  /// only ("SERVICIO", "DESTACADO"); section labels use [sectionLabel].
  static final TextStyle overline = _sans.copyWith(
    fontSize: 10,
    height: 14 / 10,
    fontWeight: FontWeight.w700,
    letterSpacing: 0.6,
  );
}
