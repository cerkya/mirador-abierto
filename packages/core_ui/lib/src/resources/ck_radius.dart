/// Corner-radius scale — one place for radii so the shape language stays
/// consistent (inputs/buttons 12, cards 16, sheets 24, chips/pills full).
///
/// Concentric rule: when a rounded element sits INSIDE another rounded
/// element, the inner radius should be `outer − padding` so the curves stay
/// concentric (a 16-radius card with 8 padding → 8-radius inner). Use
/// [inner] to compute it. Never let an inner corner exceed its outer.
abstract final class CkRadius {
  /// 8 — small chips, tight inner surfaces, thumbnails.
  static const double sm = 8;

  /// 12 — inputs and small cards. Buttons are [pill].
  static const double md = 12;

  /// 16 — cards, panels, the standard container radius.
  static const double lg = 16;

  /// 24 — sheets (top), large hero surfaces, modals.
  static const double xl = 24;

  /// 28 — the top corners of bottom sheets.
  static const double sheet = 28;

  /// 999 — fully-rounded pills / stadiums / circular chips.
  static const double pill = 999;

  /// Concentric inner radius for content nested [padding] inside a container
  /// of radius [outer]. Clamped at 0 so tight paddings don't invert.
  static double inner(double outer, double padding) =>
      (outer - padding).clamp(0, outer);
}
