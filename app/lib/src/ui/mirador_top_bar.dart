import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';

import 'mirador_tokens.dart';

class MiradorTopBar extends StatelessWidget {
  const MiradorTopBar({
    required this.onListen,
    required this.onAvisos,
    this.listening = false,
    this.avisosUnread = false,
    this.avisosLabel = 'Avisos',
    super.key,
  });

  static const double height = 52;
  static const double target = 44;

  final VoidCallback onListen;
  final VoidCallback onAvisos;
  final bool listening;
  final bool avisosUnread;
  final String avisosLabel;

  @override
  Widget build(BuildContext context) {
    final tokens = context.mirador;
    final ink = context.ck.textPrimary;
    return SafeArea(
      bottom: false,
      child: SizedBox(
        height: height,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 8, 0),
          child: Row(
            children: [
              Semantics(
                label: 'Mirador, inicio',
                image: true,
                excludeSemantics: true,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.asset(
                    'assets/mirador_logo.png',
                    width: 30,
                    height: 30,
                  ),
                ),
              ),
              const Spacer(),
              Semantics(
                button: true,
                toggled: listening,
                label: 'Escuchar esta pantalla',
                onTap: onListen,
                excludeSemantics: true,
                child: InkWell(
                  onTap: onListen,
                  borderRadius: BorderRadius.circular(22),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: target),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            listening ? CkIcons.close : CkIcons.play,
                            size: 18,
                            color: ink,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            'Escuchar',
                            maxLines: 1,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w500,
                              color: ink,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              _IconTarget(
                label: avisosLabel,
                icon: CkIcons.notifications,
                color: tokens.link,
                onTap: onAvisos,
                badge: avisosUnread ? tokens.badgeDot : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _IconTarget extends StatelessWidget {
  const _IconTarget({
    required this.label,
    required this.icon,
    required this.color,
    required this.onTap,
    this.badge,
  });

  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  final Color? badge;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: label,
      child: Semantics(
        button: true,
        label: label,
        onTap: onTap,
        excludeSemantics: true,
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: SizedBox(
            width: MiradorTopBar.target,
            height: MiradorTopBar.target,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Icon(icon, size: 23, color: color),
                if (badge != null)
                  Positioned(
                    top: 9,
                    right: 9,
                    child: Container(
                      key: const ValueKey('mirador-badge'),
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: badge,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
