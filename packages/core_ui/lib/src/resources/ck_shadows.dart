import 'package:flutter/material.dart';

import 'ck_colors.dart';
import 'ck_scheme.dart';

/// Elevation/shadow scale. Soft, navy-tinted (never harsh pure black),
/// blur ≈ 2-3× the y-offset, spread 0. One consistent light source.
///
/// Dark strategy: navy shadows are near-invisible on `#0B1426`, so dark
/// surfaces elevate mostly via a lighter surface tint (see [CkScheme.surface]
/// vs `bg`) plus a slightly deeper navy shadow for the drop. Prefer
/// [CkShadows.of] / [CkScheme.cardShadow] over the fixed lists so the shadow
/// tracks the active theme.
abstract final class CkShadows {
  /// Resting cards (feed/job cards) in LIGHT: layered hairline + soft ambient.
  /// Exposed on `CkScheme.light.cardShadow`.
  static const card = CkColors.lightCardShadow;

  /// Resting cards in DARK: a deeper, single navy drop (the surface tint does
  /// the elevation; this just anchors the card to the background).
  static const cardDark = CkColors.darkCardShadow;

  /// Floating chrome over content (map panes, pickers, floating chips).
  static const floating = <BoxShadow>[
    BoxShadow(color: Color(0x14081B3A), offset: Offset(0, 4), blurRadius: 12),
  ];

  /// Transient overlays (toasts) that must read over any background — LIGHT.
  static const overlay = <BoxShadow>[
    BoxShadow(color: Color(0x1F000000), offset: Offset(0, 6), blurRadius: 20),
  ];

  /// Transient overlays — DARK: navy-tinted (pure black is invisible here).
  static const overlayDark = <BoxShadow>[
    BoxShadow(color: Color(0x66040A16), offset: Offset(0, 6), blurRadius: 20),
  ];

  /// Floating glass surfaces (the dock / rail). One soft directional drop; the
  /// tint deepens in dark so the glass separates from the content behind it.
  static const glass = <BoxShadow>[
    BoxShadow(color: Color(0x1F081B3A), offset: Offset(0, 10), blurRadius: 24),
  ];
  static const glassDark = <BoxShadow>[
    BoxShadow(color: Color(0x66040A16), offset: Offset(0, 10), blurRadius: 24),
  ];

  /// Theme-aware resting-card shadow — the drop that goes with [CkScheme].
  static List<BoxShadow> of(BuildContext context) => context.ck.cardShadow;

  /// Theme-aware transient-overlay shadow (toasts).
  static List<BoxShadow> overlayOf(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? overlayDark : overlay;

  /// Theme-aware glass-dock shadow.
  static List<BoxShadow> glassOf(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? glassDark : glass;
}
