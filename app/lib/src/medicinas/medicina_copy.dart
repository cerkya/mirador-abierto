import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';

import 'medicina_models.dart';

/// What the registro of a medicine is worth, or that there is none.
enum MedicinaVeredicto { vigente, vencido, otro, noEncontrado }

extension MedicinaVeredictoCopy on MedicinaVeredicto {
  String get chip => switch (this) {
    MedicinaVeredicto.vigente => 'Todo en orden',
    MedicinaVeredicto.vencido || MedicinaVeredicto.otro => 'Ten cuidado',
    MedicinaVeredicto.noEncontrado => 'Revisa el nombre',
  };

  String get title => switch (this) {
    MedicinaVeredicto.vigente => 'Registro INVIMA vigente',
    MedicinaVeredicto.vencido ||
    MedicinaVeredicto.otro => 'Su registro INVIMA no está vigente',
    MedicinaVeredicto.noEncontrado => 'No encontramos este registro',
  };

  CkSemantic get tone => switch (this) {
    MedicinaVeredicto.vigente => CkSemantic.success,
    _ => CkSemantic.warning,
  };
}

/// The paragraph under the title when nothing matched [query].
String noEncontradoBody(String query) =>
    'No encontramos “$query” en la lista del INVIMA. ¿Está bien escrito? '
    'Prueba con otro nombre o con el número de registro.';

const _askPharmacist = 'Habla con tu farmacéutico antes de usarlo.';

extension MedicinaCopy on Medicina {
  MedicinaEstado get _estadoHoy {
    final fecha = vence;
    final vencio =
        fecha != null && fecha.isBefore(DateUtils.dateOnly(DateTime.now()));
    return estado == MedicinaEstado.vigente && vencio
        ? MedicinaEstado.vencido
        : estado;
  }

  MedicinaVeredicto get veredicto => switch (_estadoHoy) {
    MedicinaEstado.vigente => MedicinaVeredicto.vigente,
    MedicinaEstado.vencido => MedicinaVeredicto.vencido,
    MedicinaEstado.otro => MedicinaVeredicto.otro,
  };

  String get body {
    final fecha = vence;
    return switch (_estadoHoy) {
      MedicinaEstado.vigente =>
        fecha == null
            ? 'El INVIMA lo tiene como vigente.'
            : 'Vence en ${fechaLarga(fecha)}.',
      MedicinaEstado.vencido =>
        fecha == null
            ? 'Su registro está vencido. $_askPharmacist'
            : 'Venció el ${fechaLarga(fecha)}. $_askPharmacist',
      MedicinaEstado.otro =>
        'El INVIMA no lo tiene como vigente. $_askPharmacist',
    };
  }

  String get spoken => '${veredicto.title}. $body';
}
