import 'package:flutter/material.dart';

@immutable
class MiradorTokens extends ThemeExtension<MiradorTokens> {
  const MiradorTokens({
    required this.soft,
    required this.hairline,
    required this.chosen,
    required this.onChosen,
    required this.tabBar,
    required this.onTabBar,
    required this.tabSelected,
    required this.onTabSelected,
    required this.routePill,
    required this.onRoutePill,
    required this.badgeDot,
    required this.link,
    required this.selection,
    required this.statusGreen,
    required this.statusRed,
    required this.statusAmber,
  });

  final Color soft;
  final Color hairline;
  final Color chosen;
  final Color onChosen;
  final Color tabBar;
  final Color onTabBar;
  final Color tabSelected;
  final Color onTabSelected;
  final Color routePill;
  final Color onRoutePill;
  final Color badgeDot;
  final Color link;
  final Color selection;
  final Color statusGreen;
  final Color statusRed;
  final Color statusAmber;

  static const double radius = 18;
  static const double pillRadius = 999;

  static const light = MiradorTokens(
    soft: Color(0xFFF3F5F8),
    hairline: Color(0xFFE3E7EE),
    chosen: Color(0xFF0B1524),
    onChosen: Color(0xFFFFFFFF),
    tabBar: Color(0xFF0B1524),
    onTabBar: Color(0xFFC9D1DD),
    tabSelected: Color(0xFFFFFFFF),
    onTabSelected: Color(0xFF0B1524),
    routePill: Color(0xFFC0271B),
    onRoutePill: Color(0xFFFFFFFF),
    badgeDot: Color(0xFFC2261B),
    link: Color(0xFF2457F5),
    selection: Color(0xFFD6E0FE),
    statusGreen: Color(0xFF0B7A53),
    statusRed: Color(0xFFC2261B),
    statusAmber: Color(0xFFB45309),
  );

  static const dark = MiradorTokens(
    soft: Color(0xFF152136),
    hairline: Color(0xFF26344B),
    chosen: Color(0xFFF1F4F9),
    onChosen: Color(0xFF0B1524),
    tabBar: Color(0xFF1B2A44),
    onTabBar: Color(0xFFC9D1DD),
    tabSelected: Color(0xFFF1F4F9),
    onTabSelected: Color(0xFF0B1524),
    routePill: Color(0xFFC0271B),
    onRoutePill: Color(0xFFFFFFFF),
    badgeDot: Color(0xFFFF8B80),
    link: Color(0xFF8CAEFF),
    selection: Color(0xFF2A3F6E),
    statusGreen: Color(0xFF4FD3A0),
    statusRed: Color(0xFFFF8B80),
    statusAmber: Color(0xFFF2B25E),
  );

  @override
  MiradorTokens copyWith({Color? tabSelected, Color? routePill}) =>
      MiradorTokens(
        soft: soft,
        hairline: hairline,
        chosen: chosen,
        onChosen: onChosen,
        tabBar: tabBar,
        onTabBar: onTabBar,
        tabSelected: tabSelected ?? this.tabSelected,
        onTabSelected: onTabSelected,
        routePill: routePill ?? this.routePill,
        onRoutePill: onRoutePill,
        badgeDot: badgeDot,
        link: link,
        selection: selection,
        statusGreen: statusGreen,
        statusRed: statusRed,
        statusAmber: statusAmber,
      );

  @override
  MiradorTokens lerp(ThemeExtension<MiradorTokens>? other, double t) {
    if (other is! MiradorTokens) return this;
    Color c(Color a, Color b) => Color.lerp(a, b, t)!;
    return MiradorTokens(
      soft: c(soft, other.soft),
      hairline: c(hairline, other.hairline),
      chosen: c(chosen, other.chosen),
      onChosen: c(onChosen, other.onChosen),
      tabBar: c(tabBar, other.tabBar),
      onTabBar: c(onTabBar, other.onTabBar),
      tabSelected: c(tabSelected, other.tabSelected),
      onTabSelected: c(onTabSelected, other.onTabSelected),
      routePill: c(routePill, other.routePill),
      onRoutePill: c(onRoutePill, other.onRoutePill),
      badgeDot: c(badgeDot, other.badgeDot),
      link: c(link, other.link),
      selection: c(selection, other.selection),
      statusGreen: c(statusGreen, other.statusGreen),
      statusRed: c(statusRed, other.statusRed),
      statusAmber: c(statusAmber, other.statusAmber),
    );
  }
}

extension MiradorTokensContext on BuildContext {
  MiradorTokens get mirador =>
      Theme.of(this).extension<MiradorTokens>() ?? MiradorTokens.light;
}
