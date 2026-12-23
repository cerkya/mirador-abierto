import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../resources/ck_icons.dart';
import '../resources/ck_motion.dart';
import '../resources/ck_radius.dart';
import '../resources/ck_scheme.dart';
import '../resources/ck_text_styles.dart';

/// Design-system Input (`components/forms/Input.jsx`): label above,
/// 52px tall, 12px radius, 1.5px border (blue + focus ring on focus),
/// optional leading icon, helper/error below. `obscurable` adds the
/// show/hide password toggle.
///
/// Focus feedback (B.3): the border animates to blue and a soft blue glow
/// blooms behind the field, and the label tints blue700 — all on
/// [CkMotion.fast] and reduce-motion aware.
class CkInput extends StatefulWidget {
  final String? label;
  final String? helper;
  final String? error;

  /// Draws the error styling (red border, red label) without any message —
  /// for a rejection owned by another field (for example a wrong email +
  /// password pair, whose text lives under the password). Ignored when
  /// [error] is set.
  final bool invalid;
  final String? placeholder;
  final IconData? icon;
  final bool obscurable;
  final bool multiline;
  final int? maxLength;
  final TextInputType? keyboardType;
  final TextEditingController? controller;
  final ValueChanged<String>? onChanged;
  final List<TextInputFormatter>? inputFormatters;
  final bool autofocus;
  final FocusNode? focusNode;
  final List<String>? autofillHints;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onSubmitted;
  final bool enabled;

  /// Trailing widget inside the field border (for example the ±$500 steppers
  /// of the offer sheet). Ignored when [obscurable] draws its own toggle.
  final Widget? suffix;

  /// Optional widget at the end of the label row (for example a «Completado con
  /// IA» tag). Ignored without a [label].
  final Widget? labelTrailing;

  const CkInput({
    super.key,
    this.label,
    this.labelTrailing,
    this.helper,
    this.error,
    this.invalid = false,
    this.placeholder,
    this.icon,
    this.obscurable = false,
    this.multiline = false,
    this.maxLength,
    this.keyboardType,
    this.controller,
    this.onChanged,
    this.inputFormatters,
    this.autofocus = false,
    this.focusNode,
    this.autofillHints,
    this.textInputAction,
    this.onSubmitted,
    this.enabled = true,
    this.suffix,
  });

  @override
  State<CkInput> createState() => _CkInputState();
}

class _CkInputState extends State<CkInput> {
  bool _obscured = true;
  bool _focused = false;

  // Own the FocusNode only when the caller didn't provide one.
  FocusNode? _ownNode;
  FocusNode get _node => widget.focusNode ?? (_ownNode ??= FocusNode());

  @override
  void initState() {
    super.initState();
    _node.addListener(_onFocusChange);
  }

  @override
  void didUpdateWidget(covariant CkInput oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusNode != widget.focusNode) {
      oldWidget.focusNode?.removeListener(_onFocusChange);
      _ownNode?.removeListener(_onFocusChange);
      _node.addListener(_onFocusChange);
    }
  }

  void _onFocusChange() {
    if (_focused != _node.hasFocus) setState(() => _focused = _node.hasFocus);
  }

  @override
  void dispose() {
    widget.focusNode?.removeListener(_onFocusChange);
    _ownNode
      ?..removeListener(_onFocusChange)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ck = context.ck;
    final obscure = widget.obscurable && _obscured;
    final enabled = widget.enabled;
    final hasError = widget.error != null || widget.invalid;
    final focusAccent = ck.accentBlue;
    final radius = BorderRadius.circular(CkRadius.lg);

    // Soft blue glow behind the field when focused (and not in error).
    final glow = (_focused && !hasError)
        ? [
            BoxShadow(
              color: focusAccent.withValues(alpha: 0.12),
              blurRadius: 3,
              spreadRadius: 1,
            ),
          ]
        : const <BoxShadow>[];

    final fieldBox = AnimatedContainer(
      duration: ckMotion(context, CkMotion.fast),
      curve: CkMotion.curve,
      decoration: BoxDecoration(borderRadius: radius, boxShadow: glow),
      child: TextField(
        controller: widget.controller,
        focusNode: _node,
        enabled: enabled,
        onChanged: widget.onChanged,
        onSubmitted: widget.onSubmitted,
        textInputAction: widget.textInputAction,
        autofillHints: widget.autofillHints,
        obscureText: obscure,
        autofocus: widget.autofocus,
        maxLength: widget.maxLength,
        maxLines: widget.multiline ? 5 : 1,
        minLines: widget.multiline ? 4 : 1,
        keyboardType:
            widget.keyboardType ??
            (widget.multiline ? TextInputType.multiline : null),
        inputFormatters: widget.inputFormatters,
        style: CkTextStyles.bodyLarge.copyWith(color: ck.textPrimary),
        decoration: InputDecoration(
          hint: widget.placeholder == null
              ? null
              : ExcludeSemantics(
                  child: Text(
                    widget.placeholder!,
                    maxLines: widget.multiline ? 3 : 1,
                    overflow: TextOverflow.ellipsis,
                    style: CkTextStyles.bodyLarge.copyWith(color: ck.textMuted),
                  ),
                ),
          errorText: widget.error,
          helperText: widget.error == null ? widget.helper : null,
          // Material caps both at one line with an ellipsis, which cut
          // the actionable half of long errors.
          errorMaxLines: 4,
          helperMaxLines: 4,
          helperStyle: CkTextStyles.caption.copyWith(color: ck.textSecondary),
          errorStyle: CkTextStyles.caption.copyWith(color: ck.accentError),
          counterText: '',
          // Explicit padding + isDense so the OutlineInputBorder hugs the
          // full field; the fixed-height constraint alone made the focus
          // ring render shorter than the box.
          isDense: true,
          contentPadding: widget.multiline
              ? const EdgeInsets.symmetric(horizontal: 14, vertical: 14)
              : const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
          prefixIcon: widget.icon != null && !widget.multiline
              ? Icon(widget.icon, size: 22, color: ck.textMuted)
              : null,
          suffixIcon: widget.obscurable
              ? IconButton(
                  tooltip: _obscured
                      ? 'Mostrar contraseña'
                      : 'Ocultar contraseña',
                  onPressed: () => setState(() => _obscured = !_obscured),
                  icon: Icon(
                    obscure ? CkIcons.visible : CkIcons.visibleOff,
                    size: 22,
                    color: ck.textMuted,
                  ),
                )
              : widget.suffix != null
              ? Semantics(container: true, child: widget.suffix)
              : (widget.invalid && widget.error == null
                    ? Icon(CkIcons.error, size: 22, color: ck.accentError)
                    : null),
          constraints: widget.multiline
              ? null
              : const BoxConstraints(minHeight: 52),
          enabledBorder: OutlineInputBorder(
            borderRadius: radius,
            borderSide: BorderSide(
              color: hasError ? ck.accentError : ck.controlBorder,
              width: 1.5,
            ),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: radius,
            borderSide: BorderSide(
              color: hasError ? ck.accentError : focusAccent,
              width: 1.5,
            ),
          ),
          errorBorder: OutlineInputBorder(
            borderRadius: radius,
            borderSide: BorderSide(color: ck.accentError, width: 1.5),
          ),
          focusedErrorBorder: OutlineInputBorder(
            borderRadius: radius,
            borderSide: BorderSide(color: ck.accentError, width: 1.5),
          ),
          disabledBorder: OutlineInputBorder(
            borderRadius: radius,
            borderSide: BorderSide(color: ck.controlBorder, width: 1.5),
          ),
        ),
      ),
    );

    final field = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.label != null) ...[
          Row(
            children: [
              Expanded(
                child: AnimatedDefaultTextStyle(
                  duration: ckMotion(context, CkMotion.fast),
                  curve: CkMotion.curve,
                  style: CkTextStyles.labelSmall.copyWith(
                    color: hasError
                        ? ck.accentError
                        : (_focused ? ck.accentBlue : ck.textPrimary),
                  ),
                  child: ExcludeSemantics(child: Text(widget.label!)),
                ),
              ),
              ?widget.labelTrailing,
            ],
          ),
          const SizedBox(height: 6),
        ],
        if (widget.label != null)
          Semantics(
            container: true,
            label: widget.label,
            hint: widget.placeholder,
            child: fieldBox,
          )
        else
          fieldBox,
      ],
    );

    // Disabled: mute + non-interactive. TextField already blocks input when
    // enabled is false; the opacity communicates it visually.
    if (!enabled) {
      return Opacity(opacity: 0.5, child: field);
    }
    return field;
  }
}
