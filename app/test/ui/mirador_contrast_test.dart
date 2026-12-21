import 'dart:math' as math;

import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mirador/src/ui/mirador_theme.dart';
import 'package:mirador/src/ui/mirador_tokens.dart';

double contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

Color over(Color fg, Color bg) => Color.alphaBlend(fg, bg);

List<(String, Color, Color, double)> pairs(CkScheme ck, MiradorTokens t) {
  final grounds = {'ground': ck.bg, 'soft': t.soft, 'surface': ck.surface};
  final texts = {
    'textPrimary': ck.textPrimary,
    'textSecondary': ck.textSecondary,
    'textMuted': ck.textMuted,
    'link': t.link,
    'accentBlue': ck.accentBlue,
    'statusGreen': t.statusGreen,
    'statusAmber': t.statusAmber,
    'statusRed': t.statusRed,
  };
  return [
    for (final g in grounds.entries)
      for (final f in texts.entries) (f.key, f.value, g.value, 4.5),
    for (final tint in [
      ('infoBg', ck.infoBg),
      ('successBg', ck.successBg),
      ('warningBg', ck.warningBg),
      ('errorBg', ck.errorBg),
    ]) ...[
      ('textPrimary on ${tint.$1}', ck.textPrimary, tint.$2, 4.5),
      ('textSecondary on ${tint.$1}', ck.textSecondary, tint.$2, 4.5),
    ],
    ('statusGreen on successBg', t.statusGreen, ck.successBg, 4.5),
    ('statusAmber on warningBg', t.statusAmber, ck.warningBg, 4.5),
    ('statusRed on errorBg', t.statusRed, ck.errorBg, 4.5),
    for (final tone in [t.statusGreen, t.statusAmber, t.statusRed])
      (
        'tone on verdict tint',
        tone,
        over(tone.withValues(alpha: 0.06), ck.bg),
        4.5,
      ),
    ('unselected tab label on the bar', t.onTabBar, t.tabBar, 4.5),
    ('selected tab label on the pill', t.onTabSelected, t.tabSelected, 4.5),
    ('selected pill on the bar', t.tabSelected, t.tabBar, 3),
    ('label on a chosen fill', t.onChosen, t.chosen, 4.5),
    ('white on the TransMilenio pill', t.onRoutePill, t.routePill, 4.5),
    ('control border on ground', ck.controlBorder, ck.bg, 3),
    ('link on selection', t.link, t.selection, 3),
    ('ink on selection', ck.textPrimary, t.selection, 4.5),
  ];
}

void main() {
  for (final (name, ck, tokens) in [
    ('Claro', MiradorTheme.lightScheme, MiradorTokens.light),
    ('Noche', MiradorTheme.darkScheme, MiradorTokens.dark),
  ]) {
    test('$name: every text pair clears its WCAG minimum', () {
      final failing = [
        for (final (label, fg, bg, min) in pairs(ck, tokens))
          if (contrast(fg, bg) < min)
            '$label ${contrast(fg, bg).toStringAsFixed(2)} < $min',
      ];
      expect(failing, isEmpty);
    });
  }

  test('Claro uses the approved Instrumento palette', () {
    final ck = MiradorTheme.lightScheme;
    final t = MiradorTokens.light;
    expect(ck.bg, const Color(0xFFFFFFFF));
    expect(ck.textPrimary, const Color(0xFF0B1524));
    expect(ck.textSecondary, const Color(0xFF4A5568));
    expect(ck.textMuted, const Color(0xFF5F6B7A));
    expect(t.link, const Color(0xFF2457F5));
    expect(t.hairline, const Color(0xFFE3E7EE));
    expect(t.soft, const Color(0xFFF3F5F8));
    expect(t.statusGreen, const Color(0xFF0B7A53));
    expect(t.statusAmber, const Color(0xFFB45309));
    expect(t.statusRed, const Color(0xFFC2261B));
    expect(t.routePill, const Color(0xFFC0271B));
    expect(t.tabBar, const Color(0xFF0B1524));
  });
}
