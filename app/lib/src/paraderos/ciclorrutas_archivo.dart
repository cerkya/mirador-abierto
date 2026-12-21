import 'dart:async';

import 'package:flutter/widgets.dart';

import '../hoy/stored_catalog.dart';
import 'ciclorrutas_api.dart';

/// The bike lanes file on the phone, kept the way the places file is:
/// the stored copy first, then a check for a new one without waiting.
class ArchivoCiclorrutas {
  ArchivoCiclorrutas(this._catalog);

  final Catalog<RedCiclorrutas> _catalog;

  /// The lanes file, or null while there is none on the phone.
  final ValueNotifier<RedCiclorrutas?> red = ValueNotifier(null);

  Future<void>? _leido;
  bool _ocupado = false;
  AppLifecycleListener? _escucha;

  /// Reads the stored copy, then checks for a new one without waiting. The
  /// first call also starts loading again each time the app comes back to
  /// the foreground, so a phone that started offline gets the file later.
  /// Once there is a file a later call does nothing.
  Future<void> cargar() {
    _escucha ??= AppLifecycleListener(onResume: () => unawaited(cargar()));
    if (red.value != null || _ocupado) return _leido ?? Future.value();
    _ocupado = true;
    return _leido = _leer();
  }

  /// Stops loading again on resume.
  void dejarDeSeguir() {
    _escucha?.dispose();
    _escucha = null;
  }

  Future<void> _leer() async {
    final guardada = await _catalog.stored();
    if (guardada != null) red.value = guardada;
    unawaited(_refrescar().whenComplete(() => _ocupado = false));
  }

  Future<void> _refrescar() async {
    final (status: _, :value) = await _catalog.refresh();
    if (value != null) red.value = value;
  }
}
