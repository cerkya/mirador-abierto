import 'dart:async';

import 'package:flutter/services.dart';

/// Tiny haptic vocabulary so the whole app speaks the same physical language.
/// Best-effort: `HapticFeedback` is a no-op on devices/emulators without a
/// vibrator, so these are always safe to call and never need a platform guard.
///
/// Five verbs, ordered by how much the user should feel them. Pick by MEANING,
/// not by strength — the same physical bump must always mean the same thing:
///
/// | Verb | Feels like | Say it when |
/// |---|---|---|
/// | [tap] | selection tick | a primary action fired — the default [CkButton] press |
/// | [selection] | selection tick | the user CHANGED a choice without committing: filter chips, segmented toggles, and threshold crossings (pull-to-refresh arming, a slider snapping a step, a value crossing a limit, a code reaching its last digit) |
/// | [confirm] | light bump | a positive milestone LANDED — already RESOLVED, not merely submitted: a form sent, an item saved, a step confirmed by the server, success toast |
/// | [warning] | medium bump | the user is about to LOSE something: leaving a form with unsaved changes, discarding a draft, a destructive confirm sheet opening |
/// | [error] | heavy bump | something went wrong: error toast, an invalid value |
///
/// [tap] and [selection] share the same physical tick on purpose — they are
/// distinct call sites so the vocabulary can be retuned per intent later
/// without hunting through the app.
///
/// Rate: never fire two verbs for one gesture, and don't fire on every frame
/// of a continuous drag — only when a threshold is actually crossed. Shared
/// widgets ([CkChip], [CkSwitch]) tick on their own, so [tap] and [selection]
/// fire at most once per event: a handler that also ticks is absorbed.
abstract final class CkHaptics {
  static bool _tickedThisEvent = false;

  /// Crisp selection tick — the default for a primary [CkButton] tap.
  static void tap() => _tick();

  /// Selection tick for a CHOICE change or a threshold crossing (filter chip,
  /// segmented toggle, pull-to-refresh arming, slider step).
  static void selection() => _tick();

  static void _tick() {
    if (_tickedThisEvent) return;
    _tickedThisEvent = true;
    scheduleMicrotask(() => _tickedThisEvent = false);
    HapticFeedback.selectionClick();
  }

  /// Soft positive bump for a completed, celebrated action. Reserve it for a
  /// RESOLVED outcome — never for "the input is complete", which is
  /// [selection]: a premature bump congratulates the user for something that
  /// may still fail.
  static void confirm() => HapticFeedback.lightImpact();

  /// Medium bump for "you're about to lose something" — unsaved changes,
  /// leaving a half-filled form, a destructive confirmation.
  static void warning() => HapticFeedback.mediumImpact();

  /// Firmer bump signalling a failure the user should notice.
  static void error() => HapticFeedback.heavyImpact();
}
