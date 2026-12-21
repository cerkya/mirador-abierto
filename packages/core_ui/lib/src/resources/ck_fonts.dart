/// Brand typefaces, bundled in core_ui (self-hosted — no runtime fetch,
/// works offline on mid-range Android).
///
/// Plus Jakarta Sans = product UI. Poppins (600/700 only) = display
/// moments, taglines and the PIN numerals.
abstract final class CkFonts {
  /// Package name for `TextStyle(package:)` resolution.
  static const package = 'core_ui';

  static const sans = 'PlusJakartaSans';
  static const display = 'Poppins';

  /// Fully-qualified family names (for `TextTheme.apply`, which has no
  /// package parameter).
  static const sansFamily = 'packages/core_ui/PlusJakartaSans';
  static const displayFamily = 'packages/core_ui/Poppins';
}
