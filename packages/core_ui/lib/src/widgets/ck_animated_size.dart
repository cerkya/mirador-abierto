import 'package:flutter/widgets.dart';

import '../resources/ck_motion.dart';
import '../resources/ck_scheme.dart';

/// Animates its own size to follow [child], and resizes at once under reduced
/// motion. Use it instead of [AnimatedSize]: a zero-duration [AnimatedSize]
/// marks itself dirty during layout, which a debug build rejects.
class CkAnimatedSize extends StatelessWidget {
  const CkAnimatedSize({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (context.ckReduceMotion) return child;
    return AnimatedSize(
      duration: CkMotion.base,
      curve: CkMotion.curve,
      alignment: Alignment.topCenter,
      child: child,
    );
  }
}
