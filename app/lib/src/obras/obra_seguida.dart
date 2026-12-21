import 'package:equatable/equatable.dart';

import '../mercado/mercado_copy.dart';
import 'obra.dart';

/// A followed work: its current state and the state the person last saw.
class ObraSeguida extends Equatable {
  const ObraSeguida({required this.actual, required this.vista});

  /// Starts following [obra], with nothing new yet.
  const ObraSeguida.nueva(Obra obra) : actual = obra, vista = obra;

  final Obra actual;
  final Obra vista;

  String get id => actual.id;

  /// What changed since the person last looked, in reading order.
  List<String> get cambios => cambiosEntre(vista, actual);

  ObraSeguida conActual(Obra obra) => ObraSeguida(actual: obra, vista: vista);

  ObraSeguida get vistaAhora => ObraSeguida.nueva(actual);

  static ObraSeguida? tryFromJson(Object? raw) {
    final actual = Obra.tryFromJson(raw);
    if (actual == null || raw is! Map) return null;
    final vista = Obra.tryFromJson(raw['vista']);
    return ObraSeguida(
      actual: actual,
      vista: vista?.id == actual.id ? vista! : actual,
    );
  }

  Map<String, Object> toJson() => {...actual.toJson(), 'vista': vista.toJson()};

  @override
  List<Object?> get props => [actual, vista];
}

String _fecha(String? iso) {
  final d = iso == null ? null : DateTime.tryParse(iso);
  return d == null ? 'sin fecha' : fechaCorta(d);
}

String _plata(int? valor) => valor == null ? 'sin dato' : pesos(valor);

/// The changes between [antes] and [ahora] that matter to a citizen: status,
/// value, amount paid and end date.
List<String> cambiosEntre(Obra antes, Obra ahora) => [
  if (antes.estado != ahora.estado)
    'Estado: antes «${antes.estado ?? 'sin dato'}», ahora '
        '«${ahora.estado ?? 'sin dato'}».',
  if (antes.valor != ahora.valor)
    'Valor: antes ${_plata(antes.valor)}, ahora ${_plata(ahora.valor)}.',
  if (antes.pagado != ahora.pagado)
    'Pagado: antes ${_plata(antes.pagado)}, ahora ${_plata(ahora.pagado)}.',
  if (antes.fin != ahora.fin)
    'Fecha de fin: antes ${_fecha(antes.fin)}, ahora ${_fecha(ahora.fin)}.',
];
