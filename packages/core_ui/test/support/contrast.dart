import 'dart:math' as math;
import 'dart:ui';

double contrastRatio(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

enum ContrastRole {
  text(4.5),
  graphic(3);

  const ContrastRole(this.minimum);

  final double minimum;
}

class ContrastPair {
  const ContrastPair(this.name, this.foreground, this.background, this.role);

  final String name;
  final Color foreground;
  final Color background;
  final ContrastRole role;

  double get ratio => contrastRatio(foreground, background);

  bool get passes => ratio >= role.minimum;

  @override
  String toString() =>
      '$name: ${ratio.toStringAsFixed(2)} < ${role.minimum} (${role.name})';
}
