import 'package:flutter/material.dart';

import 'ck_colors.dart';

/// Theme-aware brand surface/text tokens so screens can support light AND dark.
///
/// Brand accents (`CkColors.blue/cyan/purple`, semantic success/error)
/// stay constant across themes — only neutrals (page/surface/text/border) flip.
/// Read via `context.ck` and migrate `CkColors.bg/surfaceCard/navy/ink*/border`
/// call sites to the matching token so dark mode renders correctly.
@immutable
class CkScheme extends ThemeExtension<CkScheme> {
  final Color bg;
  final Color surface;
  final Color surfaceSunken;
  final Color border;

  /// Outline of a control whose edge is its only boundary. [border] stays the
  /// decorative hairline for cards and dividers.
  final Color controlBorder;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;

  /// Semantic tint backgrounds for banners/alerts/pills. The foregrounds
  /// (`CkColors.blue/success/warning/error`) stay constant; only these soft
  /// backgrounds flip with the theme so they don't stay light in dark mode.
  final Color infoBg;
  final Color successBg;
  final Color warningBg;
  final Color errorBg;

  /// Brand-accent tint backgrounds (chips, selected states, tag pills). Same
  /// contract as the semantic tints above: foregrounds stay the fixed accents
  /// (`CkColors.blue/purple`); only these soft backgrounds flip with the theme.
  final Color accentBlueBg;
  final Color accentPurpleBg;

  /// Accent FOREGROUNDS (text/icons/borders) that must stay legible per theme.
  /// Light uses the AA tones (`blue800`/`error700`/`success700`, design system
  /// v11); dark swaps in the desaturated
  /// `*Dark` variants so they don't vibrate on the navy surfaces. Prefer these
  /// for foreground accents that sit on `surface`/`bg`; keep the fixed
  /// `CkColors.blue/purple/error` for fills where the theme owns the contrast.
  final Color accentBlue;
  final Color accentPurple;
  final Color accentError;

  /// The remaining semantic FOREGROUNDS, same contract as [accentError]: light
  /// keeps the brand tones, dark swaps in the lighter variants so an icon or a
  /// rail on `successBg`/`warningBg` stays legible instead of going muddy.
  final Color accentSuccess;
  final Color accentWarning;

  /// Star rating fill: the darker gold in light, the brand yellow in dark.
  final Color star;

  /// Elevation shadow tuned to the theme — navy-tinted and soft in light,
  /// a deeper navy in dark (pure-black shadows are invisible on `#0B1426`,
  /// so dark also leans on lighter surface tints for elevation).
  final List<BoxShadow> cardShadow;

  /// Modal scrim opacity/color for this theme (dark uses a deeper scrim).
  final Color scrim;

  /// Fill of the viewer's OWN message bubble.
  ///
  /// Navy in light: the read tick (CkColors.cyan) measures 8.27:1 on it, versus
  /// 1.61:1 on the old CkColors.blue fill — cyan on blue was the whole bug.
  /// In dark, navy would measure 1.08:1 against the #0B1426 background: the
  /// bubble would vanish AND read darker than the peer's, inverting the
  /// hierarchy. #15294A (the existing dark accentBlueBg value) keeps the cyan
  /// at 7.02:1 while separating from the background like the peer bubble does.
  final Color bubbleMine;

  /// Border of the own bubble. Transparent in light (the navy fill carries
  /// itself); in dark it is the same 1px border that makes the peer bubble
  /// visible, since dark bubbles separate by border, not by fill.
  final Color bubbleMineBorder;

  const CkScheme({
    required this.bg,
    required this.surface,
    required this.surfaceSunken,
    required this.border,
    required this.controlBorder,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.infoBg,
    required this.successBg,
    required this.warningBg,
    required this.errorBg,
    required this.accentBlueBg,
    required this.accentPurpleBg,
    required this.accentBlue,
    required this.accentPurple,
    required this.accentError,
    required this.accentSuccess,
    required this.accentWarning,
    required this.star,
    required this.cardShadow,
    required this.scrim,
    required this.bubbleMine,
    required this.bubbleMineBorder,
  });

  /// Vidrio claro / light-first brand palette (mirrors today's `CkColors`).
  static const light = CkScheme(
    bg: CkColors.bg,
    surface: CkColors.surfaceCard,
    surfaceSunken: CkColors.surfaceSunken,
    border: CkColors.border,
    controlBorder: CkColors.controlBorder,
    textPrimary: CkColors.navy,
    textSecondary: CkColors.secondaryText,
    textMuted: CkColors.textMuted,
    infoBg: CkColors.blue050,
    successBg: CkColors.successBg,
    warningBg: CkColors.warningBg,
    errorBg: CkColors.errorBg,
    accentBlueBg: CkColors.blue050,
    accentPurpleBg: CkColors.purple050,
    accentBlue: CkColors.blue800,
    accentPurple: CkColors.purple,
    accentError: CkColors.error700,
    accentSuccess: CkColors.success700,
    accentWarning: CkColors.warning,
    star: CkColors.star700,
    cardShadow: CkColors.lightCardShadow,
    scrim: CkColors.scrim,
    bubbleMine: Color(0xFF081B3A),
    bubbleMineBorder: Colors.transparent,
  );

  /// Dark palette derived from the brand navy.
  static const dark = CkScheme(
    bg: Color(0xFF0B1426),
    surface: Color(0xFF142138),
    surfaceSunken: Color(0xFF0F1A2E),
    border: Color(0xFF24324A),
    controlBorder: CkColors.controlBorderDark,
    textPrimary: Color(0xFFEAF0F8),
    textSecondary: Color(0xFFAAB6C6),
    textMuted: CkColors.textMutedDark,
    // Hue-tinted dark panels, a touch lighter than `surface` so they read.
    infoBg: Color(0xFF15294A),
    successBg: Color(0xFF123528),
    warningBg: Color(0xFF382B12),
    errorBg: Color(0xFF3A1E20),
    accentBlueBg: Color(0xFF15294A),
    accentPurpleBg: Color(0xFF2A1E4A),
    accentBlue: CkColors.blueDark,
    accentPurple: CkColors.purpleAccentDark,
    accentError: CkColors.errorDark,
    accentSuccess: CkColors.successDark,
    accentWarning: CkColors.warningDark,
    star: CkColors.star,
    cardShadow: CkColors.darkCardShadow,
    scrim: Color(0xA6081B3A), // ~65% navy — deeper than light's 55%
    // Same value as accentBlueBg above: lifts off #0B1426 like the peer
    // bubble does, instead of the light theme's near-black navy fill.
    bubbleMine: Color(0xFF15294A),
    bubbleMineBorder: Color(0xFF24324A), // == border
  );

  /// Mirador "Niebla" (mist) light palette. Opaque approximations of the
  /// translucent mist cards over the gradient, so contrast stays checkable.
  static final mistLight = light.copyWith(
    bg: const Color(0xFFA8B8CD),
    surface: const Color(0xFFE0E5EC),
    surfaceSunken: const Color(0xFFD3DBE6),
    border: const Color(0xFFF2F5F9),
    controlBorder: const Color(0xFF4A5A70),
    textPrimary: const Color(0xFF202B3B),
    textSecondary: const Color(0xFF364355),
    textMuted: const Color(0xFF4A5A70),
    infoBg: const Color(0xFFD4DDEE),
    successBg: const Color(0xFFD5EADF),
    warningBg: const Color(0xFFF1E2CE),
    errorBg: const Color(0xFFF3D9D6),
    accentBlueBg: const Color(0xFFD4DDEE),
    accentPurpleBg: const Color(0xFFE2DCF0),
    accentBlue: const Color(0xFF2F4577),
    accentPurple: const Color(0xFF5B3FA6),
    accentError: const Color(0xFFA81F14),
    accentSuccess: const Color(0xFF08573A),
    accentWarning: const Color(0xFF93420A),
    cardShadow: const [
      BoxShadow(
        color: Color(0x38202B3B),
        blurRadius: 34,
        spreadRadius: -18,
        offset: Offset(0, 16),
      ),
    ],
  );

  /// Mirador "Noche" (dark mist) palette.
  static final mistDark = dark.copyWith(
    bg: const Color(0xFF172238),
    surface: const Color(0xFF2A3750),
    surfaceSunken: const Color(0xFF1F2B42),
    border: const Color(0xFF3F4B63),
    controlBorder: const Color(0xFF8A99B3),
    textPrimary: const Color(0xFFE8EDF5),
    textSecondary: const Color(0xFFA8B5C8),
    textMuted: const Color(0xFF95A4BA),
    infoBg: const Color(0xFF263552),
    successBg: const Color(0xFF1B3A34),
    warningBg: const Color(0xFF3A3023),
    errorBg: const Color(0xFF3F2A33),
    accentBlueBg: const Color(0xFF263552),
    accentPurpleBg: const Color(0xFF33295A),
    accentBlue: const Color(0xFFA3B7E4),
    accentPurple: const Color(0xFFB7A2FF),
    accentError: const Color(0xFFFF948B),
    accentSuccess: const Color(0xFF62D6A4),
    accentWarning: const Color(0xFFF2B46E),
    cardShadow: const [
      BoxShadow(
        color: Color(0x8C000000),
        blurRadius: 34,
        spreadRadius: -18,
        offset: Offset(0, 16),
      ),
    ],
    bubbleMine: const Color(0xFF263552),
    bubbleMineBorder: const Color(0xFF3F4B63),
  );

  @override
  CkScheme copyWith({
    Color? bg,
    Color? surface,
    Color? surfaceSunken,
    Color? border,
    Color? controlBorder,
    Color? textPrimary,
    Color? textSecondary,
    Color? textMuted,
    Color? infoBg,
    Color? successBg,
    Color? warningBg,
    Color? errorBg,
    Color? accentBlueBg,
    Color? accentPurpleBg,
    Color? accentBlue,
    Color? accentPurple,
    Color? accentError,
    Color? accentSuccess,
    Color? accentWarning,
    Color? star,
    List<BoxShadow>? cardShadow,
    Color? scrim,
    Color? bubbleMine,
    Color? bubbleMineBorder,
  }) => CkScheme(
    bg: bg ?? this.bg,
    surface: surface ?? this.surface,
    surfaceSunken: surfaceSunken ?? this.surfaceSunken,
    border: border ?? this.border,
    controlBorder: controlBorder ?? this.controlBorder,
    textPrimary: textPrimary ?? this.textPrimary,
    textSecondary: textSecondary ?? this.textSecondary,
    textMuted: textMuted ?? this.textMuted,
    infoBg: infoBg ?? this.infoBg,
    successBg: successBg ?? this.successBg,
    warningBg: warningBg ?? this.warningBg,
    errorBg: errorBg ?? this.errorBg,
    accentBlueBg: accentBlueBg ?? this.accentBlueBg,
    accentPurpleBg: accentPurpleBg ?? this.accentPurpleBg,
    accentBlue: accentBlue ?? this.accentBlue,
    accentPurple: accentPurple ?? this.accentPurple,
    accentError: accentError ?? this.accentError,
    accentSuccess: accentSuccess ?? this.accentSuccess,
    accentWarning: accentWarning ?? this.accentWarning,
    star: star ?? this.star,
    cardShadow: cardShadow ?? this.cardShadow,
    scrim: scrim ?? this.scrim,
    bubbleMine: bubbleMine ?? this.bubbleMine,
    bubbleMineBorder: bubbleMineBorder ?? this.bubbleMineBorder,
  );

  @override
  CkScheme lerp(ThemeExtension<CkScheme>? other, double t) {
    if (other is! CkScheme) return this;
    return CkScheme(
      bg: Color.lerp(bg, other.bg, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceSunken: Color.lerp(surfaceSunken, other.surfaceSunken, t)!,
      border: Color.lerp(border, other.border, t)!,
      controlBorder: Color.lerp(controlBorder, other.controlBorder, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
      infoBg: Color.lerp(infoBg, other.infoBg, t)!,
      successBg: Color.lerp(successBg, other.successBg, t)!,
      warningBg: Color.lerp(warningBg, other.warningBg, t)!,
      errorBg: Color.lerp(errorBg, other.errorBg, t)!,
      accentBlueBg: Color.lerp(accentBlueBg, other.accentBlueBg, t)!,
      accentPurpleBg: Color.lerp(accentPurpleBg, other.accentPurpleBg, t)!,
      accentBlue: Color.lerp(accentBlue, other.accentBlue, t)!,
      accentPurple: Color.lerp(accentPurple, other.accentPurple, t)!,
      accentError: Color.lerp(accentError, other.accentError, t)!,
      accentSuccess: Color.lerp(accentSuccess, other.accentSuccess, t)!,
      accentWarning: Color.lerp(accentWarning, other.accentWarning, t)!,
      star: Color.lerp(star, other.star, t)!,
      cardShadow: BoxShadow.lerpList(cardShadow, other.cardShadow, t)!,
      scrim: Color.lerp(scrim, other.scrim, t)!,
      bubbleMine: Color.lerp(bubbleMine, other.bubbleMine, t)!,
      bubbleMineBorder: Color.lerp(
        bubbleMineBorder,
        other.bubbleMineBorder,
        t,
      )!,
    );
  }
}

/// `context.ck` — the active [CkScheme]. Falls back to light if unset.
extension CkSchemeContext on BuildContext {
  CkScheme get ck => Theme.of(this).extension<CkScheme>() ?? CkScheme.light;

  /// Whether the OS asked for reduced motion (accessibility). When true,
  /// collapse animations to their end state and don't run repeating loops.
  bool get ckReduceMotion => MediaQuery.of(this).disableAnimations;
}
