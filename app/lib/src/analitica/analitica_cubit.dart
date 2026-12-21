import 'dart:async';

import 'package:core/core.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// The Ajustes switch for usage data and crash reports.
class AnaliticaState extends Equatable {
  /// Creates the state.
  const AnaliticaState({required this.available, required this.on});

  /// False when this build has no PostHog, so the switch is hidden.
  final bool available;

  /// True only after the person said yes.
  final bool on;

  @override
  List<Object?> get props => [available, on];
}

/// Follows [IAnalyticsConsent] for the Ajustes switch.
class AnaliticaCubit extends Cubit<AnaliticaState> {
  /// Creates the cubit from [_consent].
  AnaliticaCubit(this._consent) : super(_read(_consent)) {
    _sub = _consent.changes.listen((_) => _show());
  }

  final IAnalyticsConsent _consent;
  StreamSubscription<AnalyticsConsent?>? _sub;

  static AnaliticaState _read(IAnalyticsConsent consent) => AnaliticaState(
    available: consent.available,
    on: consent.choice == AnalyticsConsent.granted,
  );

  /// Turns sending on or off.
  Future<void> set(bool on) async {
    await (on ? _consent.grant() : _consent.deny());
    _show();
  }

  void _show() {
    if (isClosed) return;
    emit(_read(_consent));
  }

  @override
  Future<void> close() async {
    await _sub?.cancel();
    return super.close();
  }
}
