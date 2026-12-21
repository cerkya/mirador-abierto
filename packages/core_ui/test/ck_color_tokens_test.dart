import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Design system v11 text / error tokens (redesign G-01, rows SH-1a..SH-1d).
void main() {
  test('light text-secondary is the darker #4A5564', () {
    expect(CkColors.secondaryText, const Color(0xFF4A5564));
    expect(CkScheme.light.textSecondary, const Color(0xFF4A5564));
    // The raw ramp value is unchanged in the design.
    expect(CkColors.ink500, const Color(0xFF5F6B7A));
  });

  test(
    'light text-muted is AA #5A6576 and ink400 stays the raw ramp value',
    () {
      expect(CkScheme.light.textMuted, const Color(0xFF5A6576));
      expect(CkColors.ink400, const Color(0xFF8A94A6));
    },
  );

  test('light text-muted stays lighter than text-secondary', () {
    expect(
      CkScheme.light.textMuted.computeLuminance(),
      greaterThan(CkScheme.light.textSecondary.computeLuminance()),
    );
  });

  test('dark text-muted is #8793A6', () {
    expect(CkScheme.dark.textMuted, const Color(0xFF8793A6));
  });

  test('dark accent-error is #FF7A70', () {
    expect(CkColors.errorDark, const Color(0xFFFF7A70));
    expect(CkScheme.dark.accentError, const Color(0xFFFF7A70));
  });

  accentTests();

  test('blue800 exists as #1764C6', () {
    expect(CkColors.blue800, const Color(0xFF1764C6));
  });
}

/// Design system v11 accent alignment (redesign G-02, rows SH-1e..SH-1h).
void accentTests() {
  test('light accents are the AA tones', () {
    expect(CkScheme.light.accentBlue, const Color(0xFF1764C6));
    expect(CkScheme.light.accentError, const Color(0xFFC0271B));
    expect(CkScheme.light.accentSuccess, const Color(0xFF0A7A50));
  });

  test('dark accent-purple is #9B7DFF; raw purpleDark is unchanged', () {
    expect(CkScheme.dark.accentPurple, const Color(0xFF9B7DFF));
    expect(CkColors.purpleDark, const Color(0xFF8A66FF));
  });

  test('Material primary is blue700 in light and dark', () {
    expect(CkTheme.light.colorScheme.primary, CkColors.blue700);
    expect(CkTheme.dark.colorScheme.primary, CkColors.blue700);
  });
}
