import 'package:flutter/material.dart';

import '../resources/ck_colors.dart';
import '../resources/ck_scheme.dart';
import '../utils/ck_haptics.dart';

/// The app's on/off switch: `Switch.adaptive` (Cupertino metrics and motion on
/// iOS, Material 3 elsewhere) wearing the brand tokens in both themes.
///
/// Use this instead of a raw `Switch` so every toggle looks native on the
/// platform it runs on and follows light/dark from [CkScheme]. A null
/// [onChanged] disables it, same as `Switch`. A toggle fires
/// [CkHaptics.selection].
///
/// The toggled state is exposed to screen readers by the underlying switch;
/// pass [semanticLabel] only when the surrounding row does not already name
/// the setting.
class CkSwitch extends StatelessWidget {
  final bool value;
  final ValueChanged<bool>? onChanged;
  final String? semanticLabel;

  const CkSwitch({
    required this.value,
    required this.onChanged,
    this.semanticLabel,
    super.key,
  });

  /// Track of the on state in both themes. The white thumb needs 3:1 on
  /// it, which the lighter dark-mode accent blue does not give (2.72:1).
  static const selectedTrack = CkColors.blue700;

  @override
  Widget build(BuildContext context) {
    final ck = context.ck;
    final onChanged = this.onChanged;
    final toggle = Switch.adaptive(
      value: value,
      onChanged: onChanged == null
          ? null
          : (next) {
              CkHaptics.selection();
              onChanged(next);
            },
      thumbColor: const WidgetStatePropertyAll(Colors.white),
      trackColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? selectedTrack
            : ck.controlBorder,
      ),
    );
    if (semanticLabel == null) return toggle;
    return Semantics(label: semanticLabel, child: toggle);
  }
}
