import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';

enum MiradorTab {
  hoy('Hoy', CkIcons.home, CkIcons.home),
  moverme('Moverme', CkIcons.navigation, CkIcons.navigation),
  mercado('Mercado', CkIcons.shoppingBag, CkIcons.shoppingBag),
  revisar('Revisar', CkIcons.securityGood, CkIcons.securityGood),
  ajustes('Ajustes', CkIcons.settings, CkIcons.settings);

  const MiradorTab(this.label, this.icon, this.selectedIcon);
  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

/// What Escuchar reads on Ajustes, the one tab no feature fills.
const ajustesSpoken =
    'Ajustes. Aquí cambias el tema, el tamaño de la letra y cómo te mueves '
    'por la ciudad.';
