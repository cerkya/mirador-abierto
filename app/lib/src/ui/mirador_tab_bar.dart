import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'mirador_tokens.dart';

class MiradorTabItem {
  const MiradorTabItem({required this.label, required this.icon});

  final String label;
  final IconData icon;
}

class MiradorTabBar extends StatelessWidget {
  const MiradorTabBar({
    required this.items,
    required this.selectedIndex,
    required this.onSelected,
    super.key,
  });

  static const double height = 68;
  static const double radius = 22;
  static const double sideInset = 12;
  static const double labelSize = 12.5;

  final List<MiradorTabItem> items;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final tokens = context.mirador;
    final inset = MediaQuery.viewPaddingOf(context).bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        sideInset,
        0,
        sideInset,
        math.max(14, inset + 6),
      ),
      child: Container(
        height: height,
        decoration: BoxDecoration(
          color: tokens.tabBar,
          borderRadius: BorderRadius.circular(radius),
          border: Border.all(color: tokens.hairline.withValues(alpha: 0.35)),
        ),
        child: Row(
          children: [
            for (var i = 0; i < items.length; i++)
              Expanded(
                child: _MiradorTab(
                  item: items[i],
                  selected: i == selectedIndex,
                  onTap: () => onSelected(i),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _MiradorTab extends StatelessWidget {
  const _MiradorTab({
    required this.item,
    required this.selected,
    required this.onTap,
  });

  final MiradorTabItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.mirador;
    final color = selected ? tokens.onTabSelected : tokens.onTabBar;
    return KeyedSubtree(
      key: ValueKey('tab-${item.label}'),
      child: Semantics(
        button: true,
        selected: selected,
        inMutuallyExclusiveGroup: true,
        label: item.label,
        onTap: onTap,
        excludeSemantics: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Center(
            child: Container(
              key: ValueKey('tab-pill-${item.label}'),
              height: 56,
              width: double.infinity,
              margin: const EdgeInsets.symmetric(horizontal: 4),
              decoration: BoxDecoration(
                color: selected ? tokens.tabSelected : Colors.transparent,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(item.icon, size: 20, color: color),
                  const SizedBox(height: 3),
                  Text(
                    item.label,
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.fade,
                    style: TextStyle(
                      fontSize: MiradorTabBar.labelSize,
                      height: 1.1,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                      color: color,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
