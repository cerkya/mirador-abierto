import 'package:flutter/material.dart';

import 'mirador_tokens.dart';

class MiradorCard extends StatelessWidget {
  const MiradorCard({
    required this.child,
    this.padding = EdgeInsets.zero,
    this.radius = MiradorTokens.radius,
    this.onTap,
    this.semanticLabel,
    super.key,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final VoidCallback? onTap;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final shape = BorderRadius.circular(radius);
    Widget content = Padding(padding: padding, child: child);
    if (onTap != null) {
      content = Semantics(
        button: true,
        label: semanticLabel,
        child: InkWell(onTap: onTap, borderRadius: shape, child: content),
      );
    }
    return Material(
      color: context.mirador.soft,
      borderRadius: shape,
      clipBehavior: Clip.antiAlias,
      child: content,
    );
  }
}
