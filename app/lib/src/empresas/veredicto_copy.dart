import 'package:core_ui/core_ui.dart';

import 'empresa_models.dart';

extension VeredictoCopy on Veredicto {
  String get title => switch (this) {
    Veredicto.sfc => 'Es una entidad vigilada por la Superfinanciera',
    Veredicto.sol => 'Es una entidad vigilada por la Supersolidaria',
    Veredicto.noacc => 'Existe y está al día, pero no puede recibir tu plata',
    Veredicto.norenov => 'Existe, pero no renovó su registro',
    Veredicto.cancelada => 'Su registro está cancelado',
    Veredicto.none => 'No la encontramos en ningún registro',
  };

  String get chip => switch (this) {
    Veredicto.sfc || Veredicto.sol => 'Todo en orden',
    Veredicto.noacc || Veredicto.norenov => 'Ten cuidado',
    Veredicto.cancelada || Veredicto.none => 'No pagues todavía',
  };

  String get body => switch (this) {
    Veredicto.sfc => 'Existe, está al día y la Superfinanciera la vigila.',
    Veredicto.sol =>
      'Existe y la Supersolidaria la vigila. Puede recibir ahorros de sus asociados.',
    Veredicto.noacc =>
      'Está en la Cámara de Comercio, pero no la vigila la Superfinanciera. '
          'Si te pide plata por adelantado para darte un crédito, es una señal de estafa.',
    Veredicto.norenov =>
      'Su matrícula no está al día: no la renueva hace más de un año. Pregunta por qué antes de pagarle.',
    Veredicto.cancelada =>
      'Estuvo en la Cámara de Comercio, pero su matrícula está cancelada. '
          'No le des plata hasta saber por qué.',
    Veredicto.none =>
      'Eso no prueba que sea una estafa, pero no podemos confirmar que exista. '
          'No le des plata ni datos hasta saber quién es.',
  };

  CkSemantic get tone => switch (this) {
    Veredicto.sfc || Veredicto.sol => CkSemantic.success,
    Veredicto.noacc || Veredicto.norenov => CkSemantic.warning,
    Veredicto.cancelada || Veredicto.none => CkSemantic.error,
  };

  /// Whether a superintendency lets it take people's money.
  bool get vigilada => this == Veredicto.sfc || this == Veredicto.sol;

  String get spoken => '$title. $body';
}

extension FuenteEstadoCopy on FuenteEstado {
  String get word => switch (this) {
    FuenteEstado.ok => 'Todo bien',
    FuenteEstado.alerta => 'Ojo',
    FuenteEstado.noAparece => 'No aparece',
    FuenteEstado.pendiente => 'Pendiente',
  };
}
