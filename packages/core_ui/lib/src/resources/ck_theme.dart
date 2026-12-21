import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'ck_colors.dart';
import 'ck_fonts.dart';
import 'ck_icons.dart';
import 'ck_radius.dart';
import 'ck_scheme.dart';
import 'ck_text_styles.dart';

/// Brand ThemeData (light first — the brand is light-theme-first; dark is
/// a navy-anchored counterpart). Radii per design system: buttons/inputs
/// 12, cards 16, sheets 24 top, chips pill.
abstract final class CkTheme {
  static const _lightScheme = ColorScheme(
    brightness: Brightness.light,
    primary: CkColors.blue700,
    onPrimary: Colors.white,
    secondary: CkColors.purple,
    onSecondary: Colors.white,
    tertiary: CkColors.cyan,
    onTertiary: CkColors.navy,
    error: CkColors.error,
    onError: Colors.white,
    errorContainer: CkColors.errorBg,
    onErrorContainer: CkColors.error,
    surface: CkColors.surfaceCard,
    onSurface: CkColors.ink700,
    surfaceContainerLowest: CkColors.bg,
    surfaceContainerLow: CkColors.surfaceSunken,
    outline: CkColors.border,
    outlineVariant: CkColors.ink200,
    inverseSurface: CkColors.navy,
    onInverseSurface: Colors.white,
    scrim: CkColors.scrim,
  );

  // Dark ColorScheme derives its neutrals from `CkScheme.dark` so ThemeData
  // and `context.ck` stay in sync (single source of truth). Only the fixed
  // brand accents and the darker error container are literal here.
  static final _darkScheme = ColorScheme(
    brightness: Brightness.dark,
    primary: CkColors.blue700,
    onPrimary: Colors.white,
    secondary: CkColors.purple,
    onSecondary: Colors.white,
    tertiary: CkColors.cyan,
    onTertiary: CkColors.navy,
    error: CkColors.error,
    onError: Colors.white,
    errorContainer: CkScheme.dark.errorBg,
    onErrorContainer: CkColors.error,
    surface: CkScheme.dark.surface,
    onSurface: CkScheme.dark.textPrimary,
    surfaceContainerLowest: CkScheme.dark.bg,
    surfaceContainerLow: CkScheme.dark.surfaceSunken,
    outline: CkScheme.dark.border,
    outlineVariant: CkScheme.dark.border,
    inverseSurface: Colors.white,
    onInverseSurface: CkColors.navy,
    scrim: CkColors.scrim,
  );

  static ThemeData get light => _build(_lightScheme, CkColors.surfaceCard);

  static ThemeData get dark => _build(_darkScheme, CkScheme.dark.surface);

  static ThemeData get mistLight => _mist(Brightness.light);

  static ThemeData get mistDark => _mist(Brightness.dark);

  static ThemeData _mist(Brightness brightness) {
    final isLight = brightness == Brightness.light;
    final ck = isLight ? CkScheme.mistLight : CkScheme.mistDark;
    final scheme = ColorScheme(
      brightness: brightness,
      primary: isLight ? const Color(0xFF536CA3) : const Color(0xFF4F6AAA),
      onPrimary: Colors.white,
      secondary: ck.accentPurple,
      onSecondary: isLight ? Colors.white : CkColors.navy,
      tertiary: ck.accentBlue,
      onTertiary: isLight ? Colors.white : CkColors.navy,
      error: ck.accentError,
      onError: isLight ? Colors.white : CkColors.navy,
      errorContainer: ck.errorBg,
      onErrorContainer: ck.accentError,
      surface: ck.surface,
      onSurface: ck.textPrimary,
      surfaceContainerLowest: ck.bg,
      surfaceContainerLow: ck.surfaceSunken,
      outline: ck.border,
      outlineVariant: ck.controlBorder,
      inverseSurface: isLight ? CkColors.navy : Colors.white,
      onInverseSurface: isLight ? Colors.white : CkColors.navy,
      scrim: ck.scrim,
    );
    return _build(scheme, Colors.transparent, ckOverride: ck);
  }

  static ThemeData _build(
    ColorScheme scheme,
    Color scaffoldBackground, {
    CkScheme? ckOverride,
  }) {
    final isLight = scheme.brightness == Brightness.light;
    final ck = ckOverride ?? (isLight ? CkScheme.light : CkScheme.dark);
    // Foreground for chrome that used pure white in dark — now the dark
    // scheme's softer textPrimary/Secondary so it doesn't glare.
    final onChrome = isLight ? CkColors.navy : ck.textPrimary;
    // Populate the M3 text roles from the type scale so widgets can rely on
    // `Theme.of(context).textTheme`. The type scale is theme-neutral (no
    // color), so tint each role with the scheme's primary text here — otherwise
    // the copyWith would drop the color the base textTheme carried.
    final primary = ck.textPrimary;
    final textTheme = ThemeData(brightness: scheme.brightness).textTheme
        .apply(fontFamily: CkFonts.sansFamily)
        .copyWith(
          displayLarge: CkTextStyles.displayLarge.copyWith(color: primary),
          displayMedium: CkTextStyles.displayMedium.copyWith(color: primary),
          displaySmall: CkTextStyles.displaySmall.copyWith(color: primary),
          headlineLarge: CkTextStyles.headlineLarge.copyWith(color: primary),
          headlineMedium: CkTextStyles.headlineMedium.copyWith(color: primary),
          headlineSmall: CkTextStyles.headlineSmall.copyWith(color: primary),
          titleLarge: CkTextStyles.titleLarge.copyWith(color: primary),
          titleMedium: CkTextStyles.titleMedium.copyWith(color: primary),
          titleSmall: CkTextStyles.titleSmall.copyWith(color: primary),
          bodyLarge: CkTextStyles.bodyLarge.copyWith(color: primary),
          bodyMedium: CkTextStyles.bodyMedium.copyWith(color: primary),
          bodySmall: CkTextStyles.bodySmall.copyWith(color: primary),
          labelLarge: CkTextStyles.labelLarge.copyWith(color: primary),
          labelMedium: CkTextStyles.labelMedium.copyWith(color: primary),
          labelSmall: CkTextStyles.labelSmall.copyWith(color: primary),
        );
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      extensions: <ThemeExtension<dynamic>>[ck],
      scaffoldBackgroundColor: scaffoldBackground,
      textTheme: textTheme,
      // Material builds some chrome itself (e.g. an AppBar's automatic back
      // button when nothing overrides `leading`, or a Dialog's close
      // affordance) using its own default Material icon glyphs. This wires
      // those to CkIcons so nothing Material-built falls back to the
      // Material icon font. `CkTopBar` already sets its own explicit
      // `Icon(CkIcons.arrowBack)`, so this is a backstop for chrome that
      // doesn't go through it.
      actionIconTheme: ActionIconThemeData(
        backButtonIconBuilder: (context) => const Icon(CkIcons.arrowBack),
        closeButtonIconBuilder: (context) => const Icon(CkIcons.close),
        drawerButtonIconBuilder: (context) => const Icon(CkIcons.menu),
        endDrawerButtonIconBuilder: (context) => const Icon(CkIcons.menu),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: scaffoldBackground,
        // Dark: the scheme's softer textPrimary, not pure white (B.7).
        foregroundColor: onChrome,
        elevation: 0,
        scrolledUnderElevation: 0,
        // An AppBar estimates its status-bar style from its OWN background,
        // and `Colors.transparent` is ARGB 0 — it reads as black, so every
        // transparent AppBar put white icons on the light page. Every
        // AppBar here sits on the scaffold, so follow the theme instead; the
        // black photo galleries pin `SystemUiOverlayStyle.light` themselves.
        systemOverlayStyle: isLight
            ? SystemUiOverlayStyle.dark
            : SystemUiOverlayStyle.light,
        centerTitle: false,
        titleTextStyle: CkTextStyles.headlineLarge.copyWith(color: onChrome),
      ),
      cardTheme: CardThemeData(
        color: scheme.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(CkRadius.lg),
          side: BorderSide(color: scheme.outline),
        ),
        margin: EdgeInsets.zero,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(CkRadius.md),
          borderSide: BorderSide(color: scheme.outline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(CkRadius.md),
          borderSide: BorderSide(color: scheme.outline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(CkRadius.md),
          borderSide: BorderSide(color: ck.accentBlue, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(CkRadius.md),
          borderSide: BorderSide(color: ck.accentError),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(CkRadius.md),
          ),
          textStyle: CkTextStyles.labelLarge,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(48),
          // Dark: softer textPrimary, not pure white (B.7).
          foregroundColor: onChrome,
          side: BorderSide(color: scheme.outline),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(CkRadius.md),
          ),
          textStyle: CkTextStyles.labelLarge,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: ck.accentBlue,
          textStyle: CkTextStyles.labelMedium,
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: scheme.surface,
        // A.4: theme-aware selected tint (was fixed blue050 — illegible in
        // dark). Foreground accents (checkmark/selected label) use the
        // scheme's accentBlue so they stay readable per theme.
        selectedColor: ck.accentBlueBg,
        checkmarkColor: ck.accentBlue,
        side: BorderSide(color: scheme.outline),
        shape: const StadiumBorder(),
        // Explicit color — chips resolve a null labelStyle color to the
        // chip foreground, which can end up white-on-white. Tracks the
        // active scheme so dark mode stays readable too.
        labelStyle: CkTextStyles.labelSmall.copyWith(
          fontWeight: FontWeight.w500,
          color: scheme.onSurface,
        ),
        secondaryLabelStyle: CkTextStyles.labelSmall.copyWith(
          fontWeight: FontWeight.w600,
          color: ck.accentBlue,
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: scheme.surface,
        modalBackgroundColor: scheme.surface,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(CkRadius.xl),
          ),
        ),
      ),
      dividerTheme: DividerThemeData(color: scheme.outline, thickness: 1),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        // A.15: navy-on-navy was unreadable in dark. Light keeps the branded
        // navy chip; dark uses a lighter elevated surface with light text.
        backgroundColor: isLight ? CkColors.navy : ck.surface,
        contentTextStyle: CkTextStyles.bodyMedium.copyWith(
          color: isLight ? Colors.white : ck.textPrimary,
        ),
        actionTextColor: ck.accentBlue,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(CkRadius.md),
        ),
      ),
    );
  }
}
