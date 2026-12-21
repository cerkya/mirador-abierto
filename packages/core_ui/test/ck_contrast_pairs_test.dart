import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/contrast.dart';

List<ContrastPair> schemePairs(String theme, CkScheme s) {
  final surfaces = {
    'bg': s.bg,
    'surface': s.surface,
    'surfaceSunken': s.surfaceSunken,
  };
  final tints = {
    'infoBg': s.infoBg,
    'successBg': s.successBg,
    'warningBg': s.warningBg,
    'errorBg': s.errorBg,
    'accentBlueBg': s.accentBlueBg,
    'accentPurpleBg': s.accentPurpleBg,
  };
  final foregrounds = {
    'textPrimary': s.textPrimary,
    'textSecondary': s.textSecondary,
    'textMuted': s.textMuted,
    'accentBlue': s.accentBlue,
    'accentPurple': s.accentPurple,
    'accentError': s.accentError,
    'accentSuccess': s.accentSuccess,
    'accentWarning': s.accentWarning,
  };
  return [
    for (final fg in foregrounds.entries)
      for (final bg in surfaces.entries)
        ContrastPair(
          '$theme ${fg.key} on ${bg.key}',
          fg.value,
          bg.value,
          ContrastRole.text,
        ),
    for (final fg in ['textPrimary', 'textSecondary'])
      for (final bg in tints.entries)
        ContrastPair(
          '$theme $fg on ${bg.key}',
          foregrounds[fg]!,
          bg.value,
          ContrastRole.text,
        ),
    ContrastPair(
      '$theme accentBlue on accentBlueBg',
      s.accentBlue,
      s.accentBlueBg,
      ContrastRole.text,
    ),
    ContrastPair(
      '$theme accentPurple on accentPurpleBg',
      s.accentPurple,
      s.accentPurpleBg,
      ContrastRole.text,
    ),
    ContrastPair(
      '$theme white on bubbleMine',
      Colors.white,
      s.bubbleMine,
      ContrastRole.text,
    ),
    ContrastPair(
      '$theme read tick on bubbleMine',
      CkColors.cyan,
      s.bubbleMine,
      ContrastRole.graphic,
    ),
    for (final bg in surfaces.entries)
      ContrastPair(
        '$theme controlBorder on ${bg.key}',
        s.controlBorder,
        bg.value,
        ContrastRole.graphic,
      ),
    for (final bg in surfaces.entries)
      ContrastPair(
        '$theme selected switch track on ${bg.key}',
        CkSwitch.selectedTrack,
        bg.value,
        ContrastRole.graphic,
      ),
    ContrastPair(
      '$theme switch thumb on the off track',
      Colors.white,
      s.controlBorder,
      ContrastRole.graphic,
    ),
    for (final bg in surfaces.entries)
      ContrastPair(
        '$theme focus ring on ${bg.key}',
        CkPressable.focusRing,
        bg.value,
        ContrastRole.graphic,
      ),
    for (final bg in surfaces.entries)
      ContrastPair(
        '$theme star on ${bg.key}',
        s.star,
        bg.value,
        ContrastRole.graphic,
      ),
    for (final bg in surfaces.entries)
      ContrastPair(
        '$theme error outline on ${bg.key}',
        s.accentError,
        bg.value,
        ContrastRole.graphic,
      ),
  ];
}

const fillPairs = [
  ContrastPair(
    'white on blue700 fill',
    Colors.white,
    CkColors.blue700,
    ContrastRole.text,
  ),
  ContrastPair(
    'switch thumb on the selected track',
    Colors.white,
    CkSwitch.selectedTrack,
    ContrastRole.graphic,
  ),
  ContrastPair(
    'white on navy fill',
    Colors.white,
    CkColors.navy,
    ContrastRole.text,
  ),
  ContrastPair(
    'white on error fill',
    Colors.white,
    CkColors.error,
    ContrastRole.text,
  ),
  ContrastPair(
    'white on whatsappDark fill',
    Colors.white,
    CkColors.whatsappDark,
    ContrastRole.text,
  ),
  ContrastPair(
    'white check on success fill',
    Colors.white,
    CkColors.success,
    ContrastRole.graphic,
  ),
  ContrastPair(
    'white icon on blue fill',
    Colors.white,
    CkColors.blue,
    ContrastRole.graphic,
  ),
];

const mistLightPrimary = Color(0xFF536CA3);
const mistDarkPrimary = Color(0xFF4F6AAA);

List<ContrastPair> mistPairs(
  String theme,
  CkScheme s,
  Color primary,
  List<Color> gradient,
) {
  final texts = {
    'textPrimary': s.textPrimary,
    'textSecondary': s.textSecondary,
  };
  final cardTexts = {
    ...texts,
    'textMuted': s.textMuted,
    'accentBlue': s.accentBlue,
    'accentPurple': s.accentPurple,
    'accentError': s.accentError,
    'accentSuccess': s.accentSuccess,
    'accentWarning': s.accentWarning,
  };
  final tints = {
    'infoBg': s.infoBg,
    'successBg': s.successBg,
    'warningBg': s.warningBg,
    'errorBg': s.errorBg,
    'accentBlueBg': s.accentBlueBg,
    'accentPurpleBg': s.accentPurpleBg,
  };
  return [
    for (final fg in cardTexts.entries) ...[
      ContrastPair(
        '$theme ${fg.key} on card',
        fg.value,
        s.surface,
        ContrastRole.text,
      ),
      ContrastPair(
        '$theme ${fg.key} on surfaceSunken',
        fg.value,
        s.surfaceSunken,
        ContrastRole.text,
      ),
    ],
    for (final fg in texts.entries)
      for (var i = 0; i < gradient.length; i++)
        ContrastPair(
          '$theme ${fg.key} on gradient stop $i',
          fg.value,
          gradient[i],
          ContrastRole.text,
        ),
    for (final fg in ['textPrimary', 'textSecondary'])
      for (final bg in tints.entries)
        ContrastPair(
          '$theme $fg on ${bg.key}',
          texts[fg]!,
          bg.value,
          ContrastRole.text,
        ),
    ContrastPair(
      '$theme white on accent fill',
      Colors.white,
      primary,
      ContrastRole.text,
    ),
    ContrastPair(
      '$theme controlBorder on card',
      s.controlBorder,
      s.surface,
      ContrastRole.graphic,
    ),
    ContrastPair(
      '$theme controlBorder on bg',
      s.controlBorder,
      s.bg,
      ContrastRole.graphic,
    ),
  ];
}

void main() {
  test('contrastRatio matches the WCAG reference values', () {
    expect(contrastRatio(Colors.white, Colors.black), closeTo(21, 0.01));
    expect(
      contrastRatio(const Color(0xFF777777), Colors.white),
      closeTo(4.48, 0.01),
    );
  });

  test('every scheme pair clears its WCAG minimum in light and dark', () {
    final failing = [
      ...schemePairs('light', CkScheme.light),
      ...schemePairs('dark', CkScheme.dark),
      ...fillPairs,
    ].where((pair) => !pair.passes);
    expect(failing, isEmpty);
  });

  test('every Mirador mist pair clears its WCAG minimum', () {
    final failing = [
      ...mistPairs('mist light', CkScheme.mistLight, mistLightPrimary, const [
        Color(0xFFB6C0CE),
        Color(0xFFA8B8CD),
        Color(0xFFA5B3C8),
      ]),
      ...mistPairs('mist dark', CkScheme.mistDark, mistDarkPrimary, const [
        Color(0xFF111827),
        Color(0xFF172238),
        Color(0xFF1D2945),
      ]),
    ].where((pair) => !pair.passes);
    expect(failing, isEmpty);
  });

  test('the mist themes carry the mist scheme and a clear scaffold', () {
    expect(CkTheme.mistLight.extension<CkScheme>(), CkScheme.mistLight);
    expect(CkTheme.mistDark.extension<CkScheme>(), CkScheme.mistDark);
    expect(CkTheme.mistLight.scaffoldBackgroundColor, Colors.transparent);
    expect(CkTheme.mistLight.colorScheme.primary, mistLightPrimary);
    expect(CkTheme.mistDark.colorScheme.primary, mistDarkPrimary);
    expect(CkTheme.light.extension<CkScheme>(), CkScheme.light);
    expect(CkTheme.dark.extension<CkScheme>(), CkScheme.dark);
  });

  for (final (name, theme) in [
    ('light', CkTheme.light),
    ('dark', CkTheme.dark),
  ]) {
    testWidgets('$name semantic labels and accents clear their minimum', (
      tester,
    ) async {
      late BuildContext context;
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: Builder(
            builder: (c) {
              context = c;
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      final failing = <ContrastPair>[];
      for (final status in CkSemantic.values) {
        final style = context.ckSemantic(status);
        final bg = status == CkSemantic.muted ? context.ck.surface : style.bg;
        failing.addAll(
          [
            ContrastPair(
              '$name ${status.name} label',
              style.label,
              bg,
              ContrastRole.text,
            ),
            ContrastPair(
              '$name ${status.name} accent',
              style.accent,
              bg,
              ContrastRole.graphic,
            ),
          ].where((pair) => !pair.passes),
        );
      }
      expect(failing, isEmpty);
    });
  }
}
