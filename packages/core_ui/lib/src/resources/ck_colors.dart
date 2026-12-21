import 'package:flutter/material.dart';

/// Brand color tokens — source of truth: the brand design bundle
/// `tokens/colors.css`. Ramps and semantic colors mirror the design system.
abstract final class CkColors {
  // Brand (canonical)
  static const navy = Color(0xFF081B3A); // wordmark text, headings
  static const cyan = Color(0xFF00C2FF); // accents only (chat read tick, promo)
  /// WhatsApp brand green. A third-party brand colour, so it is deliberately
  /// NOT theme-aware: WhatsApp's own button is this green in light and dark.
  static const whatsapp = Color(0xFF25D366);

  /// WhatsApp "Teal Green Dark" — white text clears AA on it (7.67:1), unlike
  /// the light green (~2:1). Used for white-label WhatsApp CTAs.
  static const whatsappDark = Color(0xFF075E54);

  static const blue = Color(0xFF2D8CFF); // support: links, active states
  /// Fill under white text (4.87:1). As text it clears AA only on the light
  /// `bg` and `surface` (3.31:1 on the dark surface), so blue text and icons
  /// use `context.ck.accentBlue`.
  static const blue700 = Color(0xFF1B6FD8);

  /// Light-mode accent-blue foreground (design `--ck-color-blue800`, AA).
  static const blue800 = Color(0xFF1764C6);
  static const purple = Color(0xFF6A3CFF); // accents only (promo, empresa)
  // Desaturated accents for DARK foregrounds. The saturated light accents
  // (`blue`/`purple`/`error`) vibrate on the navy dark surfaces; these lighter,
  // softer variants read as calm foreground text/icons on `#0B1426`. Use via
  // `context.ck.*` (which swaps them per theme) — not directly.
  static const blueDark = Color(0xFF4D9FFF);
  static const purpleDark = Color(0xFF8A66FF);

  /// Dark accent-purple FOREGROUND (design `--ck-accent-purple` in dark); the
  /// raw [purpleDark] ramp value stays #8A66FF.
  static const purpleAccentDark = Color(0xFF9B7DFF);
  static const errorDark = Color(0xFFFF7A70);
  static const bg = Color(0xFFF7F9FC); // page background
  static const border = Color(0xFFE7ECF3); // dividers, card borders
  static const secondaryText = Color(0xFF4A5564);

  /// Outline of a control whose edge is its only boundary (inputs, unselected
  /// chips, PIN boxes, secondary buttons). At least 3:1 on every surface of
  /// its theme, unlike the decorative [border].
  static const controlBorder = Color(0xFF7C8798);
  static const controlBorderDark = Color(0xFF6B7890);

  /// Light text-muted: AA on sunken surfaces and always lighter than
  /// [secondaryText]. [ink400] stays the raw "not AA for text" ramp value.
  static const textMuted = Color(0xFF5A6576);

  /// Dark text-muted (design `text-muted` on dark surfaces).
  static const textMutedDark = Color(0xFF8793A6);

  // Neutrals ramp (derived from navy)
  static const ink900 = Color(0xFF081B3A);
  static const ink700 = Color(0xFF2C3E58);
  static const ink500 = Color(0xFF5F6B7A);
  static const ink400 = Color(0xFF8A94A6);
  static const ink300 = Color(0xFFB3BCC9);
  static const ink200 = Color(0xFFD5DDE8);
  static const ink100 = Color(0xFFE7ECF3);
  static const ink050 = Color(0xFFF7F9FC);

  // Tints (chip/active/selected backgrounds)
  static const blue050 = Color(0xFFEAF3FF);
  static const blue100 = Color(0xFFD6E8FF);
  static const cyan050 = Color(0xFFE5F8FF);
  static const purple050 = Color(0xFFF0EBFF);
  static const navy050 = Color(0xFFEDF0F5);

  // Semantic status
  static const success = Color(0xFF0FA36B);
  static const successBg = Color(0xFFE6F7F0);
  static const warning = Color(0xFFB45309);
  static const warningBg = Color(0xFFFDF3E0);
  static const error = Color(0xFFD92D20);
  static const errorBg = Color(0xFFFDECEC);
  static const info = blue;
  static const infoBg = blue050;

  // Darker semantic tones for SMALL TEXT (<18px) sitting on the matching soft
  // background. Same reasoning as `blue700`: `success` reaches only ~2.9:1 on
  // `successBg` and `error` ~4.2:1 on `errorBg`, both short of WCAG AA; these
  // reach ~4.9:1 and ~5.2:1. `warning` on `warningBg` already passes (~4.6:1),
  // so it has no darker twin. Use for text/labels only — keep the base tokens
  // for icons, rails and fills.
  static const success700 = Color(0xFF0A7A50);
  static const error700 = Color(0xFFC0271B);

  /// Lighter semantic tones for DARK surfaces — the light ones go muddy on the
  /// hue-tinted dark panels (`success` reaches ~4.1:1 on the dark `successBg`,
  /// `warning` a hopeless ~2.7:1). Siblings of `errorDark`; reached via
  /// `context.ck.accentSuccess` / `.accentWarning`, not directly.
  static const successDark = Color(0xFF3FD199);
  static const warningDark = Color(0xFFF2B25C);

  // Surfaces
  static const surfaceCard = Colors.white;
  static const surfaceSunken = Color(0xFFEFF3F8);
  static const scrim = Color(0x8C081B3A); // rgba(8,27,58,.55)

  /// Star rating fill (trust signal cluster)
  static const star = Color(0xFFF5B50A);

  /// Star fill on light surfaces, where [star] reaches only 1.83:1. At least
  /// 3:1 on `bg`, `surface` and `surfaceSunken`.
  static const star700 = Color(0xFFB57C00);

  // Resting-card elevation drops, per theme. Kept here (color layer) so
  // `CkScheme` can reference them without importing `CkShadows` (which itself
  // depends on `CkScheme` for its theme-aware helpers). `CkShadows.card` /
  // `.cardDark` alias these for the widget-facing API.
  static const lightCardShadow = <BoxShadow>[
    BoxShadow(color: Color(0x0A081B3A), offset: Offset(0, 1), blurRadius: 2),
    BoxShadow(color: Color(0x0D081B3A), offset: Offset(0, 4), blurRadius: 12),
  ];
  static const darkCardShadow = <BoxShadow>[
    BoxShadow(color: Color(0x40040A16), offset: Offset(0, 2), blurRadius: 10),
  ];
}
