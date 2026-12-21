import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'mirador_tokens.dart';

abstract final class MiradorTheme {
  static const fontFamily = 'Geist';

  static final lightScheme = CkScheme.light.copyWith(
    bg: const Color(0xFFFFFFFF),
    surface: const Color(0xFFFFFFFF),
    surfaceSunken: const Color(0xFFF3F5F8),
    border: const Color(0xFFE3E7EE),
    controlBorder: const Color(0xFF6B7686),
    textPrimary: const Color(0xFF0B1524),
    textSecondary: const Color(0xFF4A5568),
    textMuted: const Color(0xFF5F6B7A),
    infoBg: const Color(0xFFE8EEFE),
    successBg: const Color(0xFFE3F3EC),
    warningBg: const Color(0xFFFDF3E7),
    errorBg: const Color(0xFFFBE4E1),
    accentBlueBg: const Color(0xFFE8EEFE),
    accentPurpleBg: const Color(0xFFEEE9F8),
    accentBlue: const Color(0xFF2457F5),
    accentPurple: const Color(0xFF5B3FA6),
    accentError: const Color(0xFFC2261B),
    accentSuccess: const Color(0xFF0B7A53),
    accentWarning: const Color(0xFFB45309),
    cardShadow: const [],
  );

  static final darkScheme = CkScheme.dark.copyWith(
    bg: const Color(0xFF0B1524),
    surface: const Color(0xFF152136),
    surfaceSunken: const Color(0xFF152136),
    border: const Color(0xFF26344B),
    controlBorder: const Color(0xFF8795AB),
    textPrimary: const Color(0xFFF1F4F9),
    textSecondary: const Color(0xFFB9C4D3),
    textMuted: const Color(0xFFA0ADBF),
    infoBg: const Color(0xFF1B2C4F),
    successBg: const Color(0xFF123428),
    warningBg: const Color(0xFF3A2A12),
    errorBg: const Color(0xFF3C1D1C),
    accentBlueBg: const Color(0xFF1B2C4F),
    accentPurpleBg: const Color(0xFF2B2450),
    accentBlue: const Color(0xFF8CAEFF),
    accentPurple: const Color(0xFFB7A2FF),
    accentError: const Color(0xFFFF8B80),
    accentSuccess: const Color(0xFF4FD3A0),
    accentWarning: const Color(0xFFF2B25E),
    cardShadow: const [],
  );

  static ThemeData get light =>
      _build(Brightness.light, lightScheme, MiradorTokens.light);

  static ThemeData get dark =>
      _build(Brightness.dark, darkScheme, MiradorTokens.dark);

  static const _tabular = [FontFeature.tabularFigures()];

  static TextStyle _geist(TextStyle base, Color color) => TextStyle(
    fontFamily: fontFamily,
    fontSize: base.fontSize,
    height: base.height,
    fontWeight: base.fontWeight,
    letterSpacing: base.letterSpacing,
    color: color,
    fontFeatures: _tabular,
  );

  static ThemeData _build(
    Brightness brightness,
    CkScheme ck,
    MiradorTokens tokens,
  ) {
    final isLight = brightness == Brightness.light;
    final scheme = ColorScheme(
      brightness: brightness,
      primary: tokens.chosen,
      onPrimary: tokens.onChosen,
      secondary: ck.accentBlue,
      onSecondary: isLight ? Colors.white : const Color(0xFF0B1524),
      tertiary: ck.accentBlue,
      onTertiary: isLight ? Colors.white : const Color(0xFF0B1524),
      error: ck.accentError,
      onError: isLight ? Colors.white : const Color(0xFF0B1524),
      errorContainer: ck.errorBg,
      onErrorContainer: ck.accentError,
      surface: ck.surface,
      onSurface: ck.textPrimary,
      surfaceContainerLowest: ck.bg,
      surfaceContainerLow: ck.surfaceSunken,
      outline: ck.border,
      outlineVariant: ck.controlBorder,
      inverseSurface: tokens.chosen,
      onInverseSurface: tokens.onChosen,
      scrim: const Color(0x99081B3A),
    );
    final ink = ck.textPrimary;
    TextStyle s(TextStyle base) => _geist(base, ink);
    final textTheme = TextTheme(
      displayLarge: s(CkTextStyles.displayLarge),
      displayMedium: s(CkTextStyles.displayMedium),
      displaySmall: s(CkTextStyles.displaySmall),
      headlineLarge: s(CkTextStyles.headlineLarge),
      headlineMedium: s(CkTextStyles.headlineMedium),
      headlineSmall: s(CkTextStyles.headlineSmall),
      titleLarge: s(CkTextStyles.titleLarge),
      titleMedium: s(CkTextStyles.titleMedium),
      titleSmall: s(CkTextStyles.titleSmall),
      bodyLarge: s(CkTextStyles.bodyLarge),
      bodyMedium: s(CkTextStyles.bodyMedium),
      bodySmall: s(CkTextStyles.bodySmall),
      labelLarge: s(CkTextStyles.labelLarge),
      labelMedium: s(CkTextStyles.labelMedium),
      labelSmall: s(CkTextStyles.labelSmall),
    );
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
    );
    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      fontFamily: fontFamily,
      colorScheme: scheme,
      extensions: <ThemeExtension<dynamic>>[ck, tokens],
      scaffoldBackgroundColor: ck.bg,
      canvasColor: ck.bg,
      textTheme: textTheme,
      primaryTextTheme: textTheme,
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: ck.accentBlue,
        selectionColor: tokens.selection,
        selectionHandleColor: ck.accentBlue,
      ),
      actionIconTheme: ActionIconThemeData(
        backButtonIconBuilder: (context) => const Icon(CkIcons.arrowBack),
        closeButtonIconBuilder: (context) => const Icon(CkIcons.close),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: ck.bg,
        foregroundColor: ink,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        systemOverlayStyle: isLight
            ? SystemUiOverlayStyle.dark
            : SystemUiOverlayStyle.light,
        titleTextStyle: _geist(
          CkTextStyles.headlineLarge,
          ink,
        ).copyWith(fontWeight: FontWeight.w700),
      ),
      cardTheme: CardThemeData(
        color: tokens.soft,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(MiradorTokens.radius),
        ),
        margin: EdgeInsets.zero,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: tokens.soft,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: ck.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: ck.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: ck.accentBlue, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: ck.accentError),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(52),
          backgroundColor: tokens.chosen,
          foregroundColor: tokens.onChosen,
          shape: const StadiumBorder(),
          textStyle: _geist(
            CkTextStyles.labelLarge,
            ink,
          ).copyWith(fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(52),
          foregroundColor: ink,
          side: BorderSide(color: ck.border),
          shape: const StadiumBorder(),
          textStyle: _geist(
            CkTextStyles.labelLarge,
            ink,
          ).copyWith(fontWeight: FontWeight.w600),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: ck.accentBlue,
          textStyle: _geist(
            CkTextStyles.labelMedium,
            ck.accentBlue,
          ).copyWith(fontWeight: FontWeight.w600),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: tokens.soft,
        selectedColor: tokens.chosen,
        checkmarkColor: tokens.onChosen,
        side: BorderSide(color: ck.border),
        shape: const StadiumBorder(),
        labelStyle: _geist(
          CkTextStyles.labelSmall,
          ink,
        ).copyWith(fontWeight: FontWeight.w500),
        secondaryLabelStyle: _geist(
          CkTextStyles.labelSmall,
          tokens.onChosen,
        ).copyWith(fontWeight: FontWeight.w600),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: ck.bg,
        modalBackgroundColor: ck.bg,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      dialogTheme: DialogThemeData(backgroundColor: ck.bg, shape: shape),
      dividerTheme: DividerThemeData(color: tokens.hairline, thickness: 1),
      listTileTheme: ListTileThemeData(
        iconColor: ck.textSecondary,
        textColor: ink,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: tokens.chosen,
        contentTextStyle: _geist(CkTextStyles.bodyMedium, tokens.onChosen),
        actionTextColor: tokens.onChosen,
        shape: shape,
      ),
    );
  }
}
