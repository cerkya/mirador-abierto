import 'package:equatable/equatable.dart';

import '../quejas/dias_habiles.dart';

/// The kinds of vehicle the pico y placa card answers for.
enum Vehiculo {
  particular('particular', 'Carro particular'),
  taxi('taxi', 'Taxi'),
  moto('moto', 'Moto');

  const Vehiculo(this.clave, this.label);

  final String clave;
  final String label;
}

/// How a rule decides who is restricted on a day.
sealed class EsquemaPicoYPlaca extends Equatable {
  const EsquemaPicoYPlaca();
}

/// Even days restrict some last digits and odd days the others.
class EsquemaParImpar extends EsquemaPicoYPlaca {
  const EsquemaParImpar({required this.diaPar, required this.diaImpar});

  final List<int> diaPar;
  final List<int> diaImpar;

  @override
  List<Object?> get props => [diaPar, diaImpar];
}

/// A pair of digits per day that moves forward on the days that advance.
class EsquemaRotacion extends EsquemaPicoYPlaca {
  const EsquemaRotacion({
    required this.pares,
    required this.diasQueAvanzan,
    required this.fechaAncla,
    required this.indiceAncla,
  });

  final List<List<int>> pares;
  final List<int> diasQueAvanzan;
  final DateTime fechaAncla;
  final int indiceAncla;

  @override
  List<Object?> get props => [pares, diasQueAvanzan, fechaAncla, indiceAncla];
}

/// Which number of the plate a rule looks at.
enum DigitoPlaca { ultimo, primero }

/// A fixed table of restricted digits per ISO weekday; a weekday that is not
/// in [porDia] has no restriction.
class EsquemaDiaFijo extends EsquemaPicoYPlaca {
  const EsquemaDiaFijo({required this.digito, required this.porDia});

  final DigitoPlaca digito;
  final Map<int, List<int>> porDia;

  @override
  List<Object?> get props => [digito, porDia];
}

/// The vehicle has no pico y placa.
class EsquemaExento extends EsquemaPicoYPlaca {
  const EsquemaExento();

  @override
  List<Object?> get props => [];
}

/// A scheme this version of the app does not know.
class EsquemaDesconocido extends EsquemaPicoYPlaca {
  const EsquemaDesconocido();

  @override
  List<Object?> get props => [];
}

/// One window of the day, from [desde] to [hasta] (HH:MM).
class Franja extends Equatable {
  const Franja({required this.desde, required this.hasta});

  final String desde;
  final String hasta;

  @override
  List<Object?> get props => [desde, hasta];
}

/// The pico y placa rule of one kind of vehicle.
class ReglaPicoYPlaca extends Equatable {
  const ReglaPicoYPlaca({
    required this.vehiculo,
    required this.vigenteDesde,
    required this.fuenteNombre,
    required this.fuenteUrl,
    required this.dias,
    required this.franjas,
    required this.esquema,
    this.vigenteHasta,
  });

  final String vehiculo;
  final DateTime? vigenteDesde;

  /// The last day the rule is in force, or null when it has no end.
  final DateTime? vigenteHasta;
  final String? fuenteNombre;
  final String? fuenteUrl;
  final List<int> dias;

  /// The restricted windows of a restricted day; empty when unreadable.
  final List<Franja> franjas;
  final EsquemaPicoYPlaca esquema;

  @override
  List<Object?> get props => [
    vehiculo,
    vigenteDesde,
    vigenteHasta,
    fuenteNombre,
    fuenteUrl,
    dias,
    franjas,
    esquema,
  ];
}

/// The rules of the city, as the server publishes them.
class ReglasPicoYPlaca extends Equatable {
  const ReglasPicoYPlaca(
    this.reglas, {
    this.ciudad,
    this.municipio,
    this.municipios = const [],
  });

  final List<ReglaPicoYPlaca> reglas;

  /// The city the rules are for, as the server names it.
  final String? ciudad;

  /// The DIVIPOLA code the server answered for, when it says.
  final String? municipio;

  /// The DIVIPOLA codes the rules cover, when the server lists them.
  final List<String> municipios;

  /// The rule of [vehiculo], or null when the file has none.
  ReglaPicoYPlaca? para(Vehiculo vehiculo) {
    for (final regla in reglas) {
      if (regla.vehiculo == vehiculo.clave) return regla;
    }
    return null;
  }

  @override
  List<Object?> get props => [reglas, ciudad, municipio, municipios];
}

/// Reads the `GET /v1/pico-y-placa` body. A rule it cannot understand is kept
/// with an unknown scheme, so it is never read as "free". Anything that is not
/// the rules throws a [FormatException].
ReglasPicoYPlaca parseReglas(Object? json) {
  if (json is! Map || json['reglas'] is! List) {
    throw const FormatException('not a pico y placa file');
  }
  final ciudad = json['ciudad'];
  final municipio = json['municipio'];
  final municipios = json['municipios'];
  return ReglasPicoYPlaca(
    [
      for (final raw in json['reglas'] as List)
        if (raw is Map && raw['vehiculo'] is String) _regla(raw),
    ],
    ciudad: ciudad is String && ciudad.isNotEmpty ? ciudad : null,
    municipio: municipio is String ? municipio : null,
    municipios: [
      if (municipios is List)
        for (final m in municipios)
          if (m is String) m,
    ],
  );
}

ReglaPicoYPlaca _regla(Map<Object?, Object?> raw) {
  final fuente = raw['fuente'];
  final horario = raw['horario'];
  final dias = horario is Map ? _digits(horario['dias']) : null;
  final url = fuente is Map ? fuente['url'] : null;
  final nombre = fuente is Map ? fuente['nombre'] : null;
  final hastaRaw = raw['vigenteHasta'];
  final vigenteHasta = _fecha(hastaRaw);
  final esquema = hastaRaw != null && vigenteHasta == null
      ? const EsquemaDesconocido()
      : _esquema(raw['esquema'], hayDias: dias != null);
  return ReglaPicoYPlaca(
    vehiculo: raw['vehiculo']! as String,
    vigenteDesde: _fecha(raw['vigenteDesde']),
    vigenteHasta: vigenteHasta,
    fuenteNombre: nombre is String && nombre.isNotEmpty ? nombre : null,
    fuenteUrl: url is String && url.isNotEmpty ? url : null,
    dias: dias ?? const [],
    franjas: horario is Map ? _franjas(horario) : const [],
    esquema: esquema,
  );
}

List<Franja> _franjas(Map<Object?, Object?> horario) {
  final raw = horario.containsKey('franjas')
      ? horario['franjas']
      : [
          {'desde': horario['desde'], 'hasta': horario['hasta']},
        ];
  if (raw is! List || raw.isEmpty) return const [];
  final franjas = <Franja>[];
  for (final item in raw) {
    if (item is! Map) return const [];
    final desde = _hora(item['desde']);
    final hasta = _hora(item['hasta']);
    if (desde == null || hasta == null || desde.compareTo(hasta) >= 0) {
      return const [];
    }
    franjas.add(Franja(desde: desde, hasta: hasta));
  }
  return franjas;
}

EsquemaPicoYPlaca _esquema(Object? raw, {required bool hayDias}) {
  if (raw is! Map) return const EsquemaDesconocido();
  if (raw['tipo'] == 'exento') return const EsquemaExento();
  if (raw['festivos'] != 'sin-medida') return const EsquemaDesconocido();
  if (raw['tipo'] == 'dia-fijo') return _diaFijo(raw);
  if (!hayDias) return const EsquemaDesconocido();
  switch (raw['tipo']) {
    case 'par-impar':
      final par = _digits(raw['restringidosDiaPar']);
      final impar = _digits(raw['restringidosDiaImpar']);
      if (par == null || impar == null) return const EsquemaDesconocido();
      return EsquemaParImpar(diaPar: par, diaImpar: impar);
    case 'rotacion':
      final paresRaw = raw['pares'];
      final avanzan = _digits(raw['diasQueAvanzan']);
      final ancla = raw['ancla'];
      if (paresRaw is! List || avanzan == null || ancla is! Map) {
        return const EsquemaDesconocido();
      }
      final pares = [for (final p in paresRaw) _digits(p)];
      final fecha = _fecha(ancla['fecha']);
      final parAncla = _digits(ancla['par']);
      if (pares.isEmpty ||
          pares.any((p) => p == null) ||
          fecha == null ||
          parAncla == null) {
        return const EsquemaDesconocido();
      }
      final resueltos = [for (final p in pares) p!];
      final indice = resueltos.indexWhere((p) => _same(p, parAncla));
      if (indice < 0) return const EsquemaDesconocido();
      return EsquemaRotacion(
        pares: resueltos,
        diasQueAvanzan: avanzan,
        fechaAncla: fecha,
        indiceAncla: indice,
      );
  }
  return const EsquemaDesconocido();
}

EsquemaPicoYPlaca _diaFijo(Map<Object?, Object?> raw) {
  final digito = switch (raw['digito']) {
    'ultimo' => DigitoPlaca.ultimo,
    'primero' => DigitoPlaca.primero,
    _ => null,
  };
  final porDiaRaw = raw['porDia'];
  if (digito == null || porDiaRaw is! Map) return const EsquemaDesconocido();
  final porDia = <int, List<int>>{};
  for (final MapEntry(:key, :value) in porDiaRaw.entries) {
    final dia = key is String && RegExp(r'^[1-7]$').hasMatch(key)
        ? int.parse(key)
        : null;
    final digitos = _digits(value);
    if (dia == null || digitos == null || digitos.any((d) => d < 0 || d > 9)) {
      return const EsquemaDesconocido();
    }
    porDia[dia] = digitos;
  }
  return EsquemaDiaFijo(digito: digito, porDia: porDia);
}

bool _same(List<int> a, List<int> b) =>
    a.length == b.length &&
    [for (var i = 0; i < a.length; i++) a[i] == b[i]].every((e) => e);

List<int>? _digits(Object? raw) {
  if (raw is! List) return null;
  final out = <int>[];
  for (final item in raw) {
    if (item is! int) return null;
    out.add(item);
  }
  return out;
}

String? _hora(Object? raw) =>
    raw is String && RegExp(r'^\d{2}:\d{2}$').hasMatch(raw) ? raw : null;

DateTime? _fecha(Object? raw) {
  if (raw is! String || !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(raw)) {
    return null;
  }
  final parsed = DateTime.tryParse(raw);
  return parsed == null
      ? null
      : DateTime.utc(parsed.year, parsed.month, parsed.day);
}

/// What the person can do today with their vehicle.
sealed class PicoYPlacaResultado extends Equatable {
  const PicoYPlacaResultado();
}

/// The vehicle may not circulate between [desde] and [hasta] (HH:MM), nor in
/// any of [otrasFranjas].
class PicoYPlacaRestringido extends PicoYPlacaResultado {
  const PicoYPlacaRestringido({
    required this.desde,
    required this.hasta,
    this.otrasFranjas = const [],
  });

  final String desde;
  final String hasta;
  final List<Franja> otrasFranjas;

  /// Every restricted window of the day, in order.
  List<Franja> get franjas => [
    Franja(desde: desde, hasta: hasta),
    ...otrasFranjas,
  ];

  @override
  List<Object?> get props => [desde, hasta, otrasFranjas];
}

/// The vehicle may circulate all day; [exento] when it never has a restriction.
class PicoYPlacaLibre extends PicoYPlacaResultado {
  const PicoYPlacaLibre({this.exento = false});

  final bool exento;

  @override
  List<Object?> get props => [exento];
}

/// The rule the app holds ended on [vigenteHasta] and the new one is not
/// known yet; it is neither "free" nor "restricted".
class PicoYPlacaVencida extends PicoYPlacaResultado {
  const PicoYPlacaVencida(this.vigenteHasta);

  final DateTime vigenteHasta;

  @override
  List<Object?> get props => [vigenteHasta];
}

/// The server holds no rules for the chosen town yet, or, [deVehiculo], none
/// for the chosen vehicle there.
class PicoYPlacaSinReglas extends PicoYPlacaResultado {
  const PicoYPlacaSinReglas({this.deVehiculo = false});

  final bool deVehiculo;

  @override
  List<Object?> get props => [deVehiculo];
}

/// The app cannot tell; it never guesses "free".
class PicoYPlacaNoSePudo extends PicoYPlacaResultado {
  const PicoYPlacaNoSePudo();

  @override
  List<Object?> get props => [];
}

/// Today's date in Bogotá (UTC-5, no daylight saving) as a UTC midnight.
DateTime fechaEnBogota(DateTime ahora) {
  final local = ahora.toUtc().subtract(const Duration(hours: 5));
  return DateTime.utc(local.year, local.month, local.day);
}

/// The number of the plate [regla] needs for a [vehiculo], or null when it
/// needs none. With no rule it asks what the Bogotá card always asked.
DigitoPlaca? digitoQuePide(ReglaPicoYPlaca? regla, Vehiculo vehiculo) =>
    switch (regla?.esquema) {
      EsquemaExento() => null,
      EsquemaDiaFijo(:final digito) => digito,
      EsquemaParImpar() || EsquemaRotacion() => DigitoPlaca.ultimo,
      EsquemaDesconocido() ||
      null => vehiculo == Vehiculo.moto ? null : DigitoPlaca.ultimo,
    };

/// Answers whether a [vehiculo] whose plate ends in [digito], and starts with
/// [primerDigito], may circulate on [fecha], using only the year, month and
/// day of [fecha].
PicoYPlacaResultado calcularPicoYPlaca(
  ReglasPicoYPlaca? reglas,
  Vehiculo vehiculo,
  int? digito,
  DateTime fecha, {
  int? primerDigito,
}) {
  const noSePudo = PicoYPlacaNoSePudo();
  final regla = reglas?.para(vehiculo);
  if (regla == null) return noSePudo;
  final dia = DateTime.utc(fecha.year, fecha.month, fecha.day);
  final vigente = regla.vigenteDesde;
  if (vigente == null || dia.isBefore(vigente)) return noSePudo;
  final vence = regla.vigenteHasta;
  if (vence != null && dia.isAfter(vence)) return PicoYPlacaVencida(vence);
  final esquema = regla.esquema;
  if (esquema is EsquemaExento) return const PicoYPlacaLibre(exento: true);
  final numero = digitoQuePide(regla, vehiculo) == DigitoPlaca.primero
      ? primerDigito
      : digito;
  if (numero == null || numero < 0 || numero > 9) return noSePudo;
  final franjas = regla.franjas;
  if (franjas.isEmpty) return noSePudo;
  final PicoYPlacaResultado restringido = PicoYPlacaRestringido(
    desde: franjas.first.desde,
    hasta: franjas.first.hasta,
    otrasFranjas: franjas.sublist(1),
  );
  const libre = PicoYPlacaLibre();
  final festivo = _esFestivo(dia);
  final trabaja = regla.dias.contains(dia.weekday) && !festivo;
  switch (esquema) {
    case EsquemaParImpar():
      if (!trabaja) return libre;
      final lista = dia.day.isEven ? esquema.diaPar : esquema.diaImpar;
      return lista.contains(numero) ? restringido : libre;
    case EsquemaRotacion():
      if (!trabaja) return libre;
      final par = esquema.pares[_indiceRotacion(esquema, dia)];
      return par.contains(numero) ? restringido : libre;
    case EsquemaDiaFijo():
      if (festivo) return libre;
      final lista = esquema.porDia[dia.weekday] ?? const <int>[];
      return lista.contains(numero) ? restringido : libre;
    case EsquemaExento() || EsquemaDesconocido():
      return noSePudo;
  }
}

bool _esFestivo(DateTime dia) => festivosColombia(
  dia.year,
).any((f) => f.year == dia.year && f.month == dia.month && f.day == dia.day);

int _indiceRotacion(EsquemaRotacion esquema, DateTime dia) {
  final ancla = esquema.fechaAncla;
  var pasos = 0;
  if (dia.isAfter(ancla)) {
    for (
      var d = ancla.add(const Duration(days: 1));
      !d.isAfter(dia);
      d = d.add(const Duration(days: 1))
    ) {
      if (esquema.diasQueAvanzan.contains(d.weekday)) pasos++;
    }
  } else {
    for (
      var d = dia.add(const Duration(days: 1));
      !d.isAfter(ancla);
      d = d.add(const Duration(days: 1))
    ) {
      if (esquema.diasQueAvanzan.contains(d.weekday)) pasos--;
    }
  }
  final total = esquema.pares.length;
  return ((esquema.indiceAncla + pasos) % total + total) % total;
}

const _meses = [
  'enero',
  'febrero',
  'marzo',
  'abril',
  'mayo',
  'junio',
  'julio',
  'agosto',
  'septiembre',
  'octubre',
  'noviembre',
  'diciembre',
];

/// "22 de diciembre de 2025".
String fechaLarga(DateTime fecha) =>
    '${fecha.day} de ${_meses[fecha.month - 1]} de ${fecha.year}';

/// "06:00" as "6:00 a. m.", "21:00" as "9:00 p. m.".
String horaCorta(String hhmm) {
  final partes = hhmm.split(':');
  final hora = int.parse(partes[0]);
  final minutos = partes[1];
  final h12 = hora % 12 == 0 ? 12 : hora % 12;
  return '$h12:$minutos ${hora < 12 ? 'a. m.' : 'p. m.'}';
}
