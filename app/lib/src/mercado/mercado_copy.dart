import '../quejas/dias_habiles.dart';
import 'precio_models.dart';

const mercadoTitle = 'Precios de Corabastos';
const mercadoLoadingMessage = 'Buscando los precios… un momento.';
const mercadoOfflineMessage =
    'Sin internet. Revisa tu conexión e intenta otra vez.';
const mercadoFailureMessage =
    'No pudimos traer los precios ahora. Intenta en un rato.';
const mercadoEmptyMessage =
    'Todavía no tenemos el boletín de Corabastos. Intenta más tarde.';
const mercadoGuardadoMessage =
    'No pudimos actualizar los precios. Estos son los últimos que guardamos.';
const mercadoPrompt = 'Escribe un producto para oír su precio.';
const mercadoNota =
    'Precio por libra en Corabastos (mayorista). '
    'En la tienda suele ser más caro.';

const _dias = [
  'lunes',
  'martes',
  'miércoles',
  'jueves',
  'viernes',
  'sábado',
  'domingo',
];

const _meses = [
  'ene.',
  'feb.',
  'mar.',
  'abr.',
  'may.',
  'jun.',
  'jul.',
  'ago.',
  'sept.',
  'oct.',
  'nov.',
  'dic.',
];

/// A date as `26 jul. 2019`.
String fechaCorta(DateTime d) => '${d.day} ${_meses[d.month - 1]} ${d.year}';

String _dia(DateTime d) =>
    '${_dias[d.weekday - 1]} ${d.day} de ${_meses[d.month - 1]}';

/// The bulletin day, as in "lunes 30 de nov.".
String diaBoletin(DateTime fecha) => _dia(fecha);

/// The line under the title that says which day the prices are from.
String etiquetaFecha(DateTime fecha, DateTime ahora) {
  final hoy = DateTime(ahora.year, ahora.month, ahora.day);
  final dia = DateTime(fecha.year, fecha.month, fecha.day);
  if (!dia.isBefore(hoy)) return 'Precios de hoy, ${_dia(dia)}';
  return !esDiaHabil(hoy)
      ? 'Precio del ${_dia(dia)} Corabastos no publica los fines de semana ni festivos.'
      : 'Precio del ${_dia(dia)}';
}

String _miles(num valor) {
  final digitos = valor.round().toString();
  final grupos = <String>[];
  for (var fin = digitos.length; fin > 0; fin -= 3) {
    grupos.insert(0, digitos.substring(fin - 3 < 0 ? 0 : fin - 3, fin));
  }
  return grupos.join('.');
}

String pesos(num valor) => '\$${_miles(valor)}';

String nombreProducto(String producto) {
  final minusculas = producto.trim().toLowerCase();
  if (minusculas.isEmpty) return minusculas;
  return minusculas[0].toUpperCase() + minusculas.substring(1);
}

typedef _Rango = ({num desde, num hasta});

_Rango? _rango(num? a, num? b) {
  final valores = [?a, ?b];
  if (valores.isEmpty) return null;
  valores.sort();
  return (desde: valores.first, hasta: valores.last);
}

String _unidad(Precio p) {
  final presentacion = p.presentacion.trim().toLowerCase();
  return p.cantidad == 1
      ? 'por $presentacion'
      : 'por $presentacion de ${_miles(p.cantidad)}';
}

String _texto(Precio p, String Function(num) formato, String conector) {
  final libra = _rango(p.libraPrimera, p.libraExtra);
  final rango = libra ?? _rango(p.precioPrimera, p.precioExtra);
  if (rango == null) return '';
  final cifra = rango.desde == rango.hasta
      ? formato(rango.hasta)
      : '$conector${formato(rango.desde)} a ${formato(rango.hasta)}';
  return libra != null ? '$cifra la libra' : '$cifra ${_unidad(p)}';
}

/// The price as the screen shows it, per libra when the weight is known.
String precioTexto(Precio p) => _texto(p, pesos, '');

/// The price as Escuchar reads it.
String precioHablado(Precio p) {
  final texto = _texto(p, (v) => _miles(v), 'de ');
  final conPesos = texto
      .replaceFirst(' la libra', ' pesos la libra')
      .replaceFirst(' por ', ' pesos por ');
  return '${nombreProducto(p.producto)}: $conPesos.';
}

num? _principal(Precio p) =>
    p.libraPrimera ?? p.libraExtra ?? p.precioPrimera ?? p.precioExtra;

/// The single figure that leads the screen for [p].
String cifraPrecio(Precio p) {
  final valor = _principal(p);
  return valor == null ? '' : pesos(valor);
}

/// What the figure of [p] is per: "la libra" or its own unit.
String unidadPrecio(Precio p) =>
    p.libraPrimera != null || p.libraExtra != null ? 'la libra' : _unidad(p);

/// When a weekly point was, [atras] points before the latest.
String cuandoSemana(int atras) => switch (atras) {
  0 => 'esta semana',
  1 => 'hace 1 semana',
  _ => 'hace $atras semanas',
};

({Variacion variacion, String texto}) deltaSemana(num antes, num ahora) {
  if (ahora == antes || antes <= 0) {
    return (
      variacion: Variacion.estable,
      texto: '= Igual que la semana anterior',
    );
  }
  final pct = ((ahora - antes).abs() / antes * 100).round();
  final cifra = pct == 0 ? 'menos de 1%' : '$pct%';
  return ahora > antes
      ? (variacion: Variacion.sube, texto: '▲ Subió $cifra esa semana')
      : (variacion: Variacion.baja, texto: '▼ Bajó $cifra esa semana');
}

String variacionTexto(Variacion? variacion) => switch (variacion) {
  Variacion.sube => 'Subió',
  Variacion.baja => 'Bajó',
  Variacion.estable || null => 'Sin cambio',
};

/// Where and when a shared price comes from.
String fuenteBoletin(DateTime fecha) =>
    'Boletín de Corabastos, Bogotá, del ${_dia(fecha)}';
