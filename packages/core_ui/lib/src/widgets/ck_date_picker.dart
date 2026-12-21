import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../resources/ck_radius.dart';
import '../resources/ck_scheme.dart';
import '../resources/ck_text_styles.dart';

/// The app's date picker: a Cupertino modal wheel on iOS, the Material dialog
/// everywhere else, behind ONE contract — the same as `showDatePicker`'s
/// essentials — so call sites never branch on platform.
///
/// Returns the picked day (time-of-day stripped), or null when dismissed.
/// All three dates are normalized to day precision and [initialDate] is
/// clamped into `[firstDate, lastDate]`, because both pickers assert on an
/// out-of-range initial value (a birth date default or «mañana» can land
/// outside a bound by the time-of-day part alone).
///
/// iOS follows the platform of the ambient [Theme], so a test (or a forced
/// platform) drives it with `ThemeData(platform: ...)`. «Listo» confirms the
/// wheel's current value, which is [initialDate] when it was never scrolled;
/// «Cancelar» or tapping the scrim returns null.
Future<DateTime?> showCkDatePicker({
  required BuildContext context,
  required DateTime initialDate,
  required DateTime firstDate,
  required DateTime lastDate,
  String? helpText,
  Locale? locale,
}) {
  final first = DateUtils.dateOnly(firstDate);
  final last = DateUtils.dateOnly(lastDate);
  var initial = DateUtils.dateOnly(initialDate);
  if (initial.isBefore(first)) initial = first;
  if (initial.isAfter(last)) initial = last;

  final platform = Theme.of(context).platform;
  if (platform != TargetPlatform.iOS) {
    return showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: first,
      lastDate: last,
      helpText: helpText,
      locale: locale,
    );
  }

  final ck = context.ck;
  final brightness = Theme.of(context).brightness;
  return showCupertinoModalPopup<DateTime>(
    context: context,
    builder: (popupContext) {
      Widget sheet = _CupertinoDateSheet(
        initial: initial,
        first: first,
        last: last,
        title: helpText,
        ck: ck,
        brightness: brightness,
      );
      if (locale != null) {
        sheet = Localizations.override(
          context: popupContext,
          locale: locale,
          child: sheet,
        );
      }
      return sheet;
    },
  );
}

class _CupertinoDateSheet extends StatefulWidget {
  final DateTime initial;
  final DateTime first;
  final DateTime last;
  final String? title;
  final CkScheme ck;
  final Brightness brightness;

  const _CupertinoDateSheet({
    required this.initial,
    required this.first,
    required this.last,
    required this.title,
    required this.ck,
    required this.brightness,
  });

  @override
  State<_CupertinoDateSheet> createState() => _CupertinoDateSheetState();
}

class _CupertinoDateSheetState extends State<_CupertinoDateSheet> {
  late DateTime _value = widget.initial;

  @override
  Widget build(BuildContext context) {
    final ck = widget.ck;
    final action = CkTextStyles.labelMedium.copyWith(
      fontSize: 16,
      fontWeight: FontWeight.w600,
      color: ck.accentBlue,
    );
    return CupertinoTheme(
      data: CupertinoThemeData(
        brightness: widget.brightness,
        textTheme: CupertinoTextThemeData(
          dateTimePickerTextStyle: TextStyle(
            fontSize: 21,
            color: ck.textPrimary,
          ),
        ),
      ),
      child: Container(
        decoration: BoxDecoration(
          color: ck.surface,
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(CkRadius.xl),
          ),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Row(
                  children: [
                    CupertinoButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: Text(
                        'Cancelar',
                        style: action.copyWith(color: ck.textSecondary),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        widget.title ?? '',
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: action.copyWith(color: ck.textPrimary),
                      ),
                    ),
                    CupertinoButton(
                      onPressed: () => Navigator.of(context).pop(_value),
                      child: Text('Listo', style: action),
                    ),
                  ],
                ),
              ),
              SizedBox(
                height: 216,
                child: CupertinoDatePicker(
                  mode: CupertinoDatePickerMode.date,
                  initialDateTime: widget.initial,
                  minimumDate: widget.first,
                  maximumDate: widget.last,
                  onDateTimeChanged: (d) => _value = DateUtils.dateOnly(d),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
