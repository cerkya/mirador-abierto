import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';

import '../ui/mirador_tokens.dart';

Color toneColor(MiradorTokens tokens, CkSemantic tone) => switch (tone) {
  CkSemantic.success => tokens.statusGreen,
  CkSemantic.warning => tokens.statusAmber,
  CkSemantic.error => tokens.statusRed,
  _ => tokens.link,
};

IconData toneIcon(CkSemantic tone) => switch (tone) {
  CkSemantic.success => CkIcons.checkCircle,
  CkSemantic.warning => CkIcons.securityWarning,
  CkSemantic.error => CkIcons.securityBad,
  _ => CkIcons.info,
};

Color toneTint(MiradorTokens tokens, Color ground, CkSemantic tone) =>
    Color.alphaBlend(toneColor(tokens, tone).withValues(alpha: 0.06), ground);

class MiradorVerdictCard extends StatelessWidget {
  const MiradorVerdictCard({
    required this.tone,
    required this.chip,
    required this.title,
    required this.body,
    this.liveRegion = false,
    super.key,
  });

  final CkSemantic tone;
  final String chip;
  final String title;
  final String body;
  final bool liveRegion;

  @override
  Widget build(BuildContext context) {
    final tokens = context.mirador;
    final ck = context.ck;
    final color = toneColor(tokens, tone);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: toneTint(tokens, ck.bg, tone),
        borderRadius: BorderRadius.circular(MiradorTokens.radius),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: ck.bg,
                  border: Border.all(color: tokens.hairline),
                ),
                child: ExcludeSemantics(
                  child: Icon(toneIcon(tone), color: color, size: 24),
                ),
              ),
              const SizedBox(width: 10),
              Flexible(
                child: Text(
                  chip,
                  style: TextStyle(
                    fontSize: 24,
                    height: 1.15,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.5,
                    color: color,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Semantics(
            header: true,
            liveRegion: liveRegion,
            child: Text(
              title,
              style: TextStyle(
                fontSize: 19,
                height: 1.3,
                fontWeight: FontWeight.w600,
                color: ck.textPrimary,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            body,
            style: TextStyle(fontSize: 15, height: 1.45, color: ck.textPrimary),
          ),
        ],
      ),
    );
  }
}
