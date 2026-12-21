import 'dart:async';

import 'package:flutter/widgets.dart';

import '../hoy/stored_catalog.dart';
import 'sitio.dart';

/// The places file on the phone as the planner reads it: the index in
/// [sitios] and where it stands in [estado].
class ArchivoSitios {
  ArchivoSitios(this._catalog);

  final Catalog<SitiosIndex> _catalog;

  /// The places file, or null while there is none on the phone.
  final ValueNotifier<SitiosIndex?> sitios = ValueNotifier(null);

  /// [SitiosEstado.listo] once there is an index; [SitiosEstado.sinDatos]
  /// when there is none and the last download failed or the phone was
  /// offline; [SitiosEstado.cargando] otherwise.
  final ValueNotifier<SitiosEstado> estado = ValueNotifier(
    SitiosEstado.cargando,
  );

  Future<void>? _leido;
  bool _ocupado = false;
  AppLifecycleListener? _escucha;

  /// Loads again each time the app comes back to the foreground, so a phone
  /// that started offline gets the file once it has a connection.
  void seguirAlVolver() {
    _escucha ??= AppLifecycleListener(onResume: () => unawaited(cargar()));
  }

  /// Stops what [seguirAlVolver] started.
  void dejarDeSeguir() {
    _escucha?.dispose();
    _escucha = null;
  }

  /// Reads the stored copy, then checks for a new one without waiting. Once
  /// there is an index a later call does nothing; until then, a call after
  /// the last check ended tries again.
  Future<void> cargar() {
    if (sitios.value != null || _ocupado) return _leido ?? Future.value();
    _ocupado = true;
    return _leido = _leer();
  }

  Future<void> _leer() async {
    final guardado = await _catalog.stored();
    if (guardado != null) _usar(guardado);
    unawaited(_refrescar().whenComplete(() => _ocupado = false));
  }

  Future<void> _refrescar() async {
    final (:status, :value) = await _catalog.refresh();
    if (value != null) {
      _usar(value);
    } else if (sitios.value == null &&
        (status == CatalogRefresh.unreachable ||
            status == CatalogRefresh.failed)) {
      estado.value = SitiosEstado.sinDatos;
    }
  }

  void _usar(SitiosIndex index) {
    sitios.value = index;
    estado.value = SitiosEstado.listo;
  }
}
