const _diasSemana = [
  'lunes',
  'martes',
  'miércoles',
  'jueves',
  'viernes',
  'sábado',
  'domingo',
];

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

const _festivosFijos = [(1, 1), (5, 1), (7, 20), (8, 7), (12, 8), (12, 25)];

const _festivosAlLunes = [
  (1, 6),
  (3, 19),
  (6, 29),
  (8, 15),
  (10, 12),
  (11, 1),
  (11, 11),
];

DateTime _dia(DateTime d) => DateTime.utc(d.year, d.month, d.day);

DateTime _alLunes(DateTime d) => d.weekday == DateTime.monday
    ? d
    : d.add(Duration(days: DateTime.daysPerWeek - d.weekday + 1));

/// Easter Sunday of [year] (Meeus/Jones/Butcher, Gregorian calendar).
DateTime domingoDePascua(int year) {
  final a = year % 19;
  final b = year ~/ 100;
  final c = year % 100;
  final d = b ~/ 4;
  final e = b % 4;
  final f = (b + 8) ~/ 25;
  final g = (b - f + 1) ~/ 3;
  final h = (19 * a + b - d - g + 15) % 30;
  final i = c ~/ 4;
  final k = c % 4;
  final l = (32 + 2 * e + 2 * i - h - k) % 7;
  final m = (a + 11 * h + 22 * l) ~/ 451;
  final month = (h + l - 7 * m + 114) ~/ 31;
  final day = (h + l - 7 * m + 114) % 31 + 1;
  return DateTime(year, month, day);
}

/// The 18 national holidays of [year], sorted: six fixed dates, seven moved to
/// the next Monday (Ley 51 de 1983) and five that follow Easter.
List<DateTime> festivosColombia(int year) {
  final pascua = DateTime.utc(
    year,
    domingoDePascua(year).month,
    domingoDePascua(year).day,
  );
  final fechas = <DateTime>[
    for (final (m, d) in _festivosFijos) DateTime.utc(year, m, d),
    for (final (m, d) in _festivosAlLunes) _alLunes(DateTime.utc(year, m, d)),
    pascua.subtract(const Duration(days: 3)),
    pascua.subtract(const Duration(days: 2)),
    pascua.add(const Duration(days: 43)),
    pascua.add(const Duration(days: 64)),
    pascua.add(const Duration(days: 71)),
  ]..sort();
  return [for (final f in fechas) DateTime(f.year, f.month, f.day)];
}

/// Whether [fecha] is neither a weekend day nor a Colombian holiday.
bool esDiaHabil(DateTime fecha) {
  final dia = _dia(fecha);
  if (dia.weekday >= DateTime.saturday) return false;
  return !festivosColombia(dia.year).any((f) => _dia(f) == dia);
}

/// The date that closes [dias] business days after [desde]; the day of [desde]
/// itself is not counted (Ley 1755 de 2015, art. 14).
DateTime sumarDiasHabiles(DateTime desde, int dias) {
  var dia = _dia(desde);
  var contados = 0;
  while (contados < dias) {
    dia = DateTime.utc(dia.year, dia.month, dia.day + 1);
    if (esDiaHabil(dia)) contados++;
  }
  return DateTime(dia.year, dia.month, dia.day);
}

/// Business days after [desde] up to and including [hasta]; 0 when [hasta] is
/// not after [desde].
int diasHabilesEntre(DateTime desde, DateTime hasta) {
  final fin = _dia(hasta);
  var dia = _dia(desde);
  var contados = 0;
  while (dia.isBefore(fin)) {
    dia = DateTime.utc(dia.year, dia.month, dia.day + 1);
    if (esDiaHabil(dia)) contados++;
  }
  return contados;
}

/// A date in Spanish words, such as `lunes 21 de diciembre de 2026`.
String fechaEnPalabras(DateTime fecha, {bool conDia = true}) {
  final texto = '${fecha.day} de ${_meses[fecha.month - 1]} de ${fecha.year}';
  return conDia ? '${_diasSemana[fecha.weekday - 1]} $texto' : texto;
}

/// The weekday holidays after [desde] up to and including [hasta], which the
/// business-day count skips.
List<DateTime> festivosDelPlazo(DateTime desde, DateTime hasta) {
  final inicio = _dia(desde);
  final fin = _dia(hasta);
  return [
    for (var year = desde.year; year <= hasta.year; year++)
      for (final f in festivosColombia(year))
        if (_dia(f).isAfter(inicio) &&
            !_dia(f).isAfter(fin) &&
            f.weekday < DateTime.saturday)
          f,
  ];
}

/// A date as day and short month, such as `13 nov`.
String fechaCorta(DateTime fecha) =>
    '${fecha.day} ${_meses[fecha.month - 1].substring(0, 3)}';
