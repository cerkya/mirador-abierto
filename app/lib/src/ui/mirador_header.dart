import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';

const miradorGutter = 20.0;

class MiradorHeader extends StatelessWidget {
  const MiradorHeader({required this.title, this.subtitle, super.key});

  static const double titleSize = 38;

  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final ck = context.ck;
    return Padding(
      padding: const EdgeInsets.only(top: 2, bottom: 6),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              header: true,
              child: Text(
                title,
                textAlign: TextAlign.left,
                style: TextStyle(
                  fontSize: titleSize,
                  height: 1.05,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -titleSize * 0.035,
                  color: ck.textPrimary,
                ),
              ),
            ),
            if (subtitle != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  subtitle!,
                  style: TextStyle(fontSize: 15, color: ck.textSecondary),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
