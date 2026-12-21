import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:equatable/equatable.dart';

/// What INVIMA says about a registro sanitario.
enum MedicinaEstado { vigente, vencido, otro }

const _accents = {
  'á': 'a',
  'à': 'a',
  'ä': 'a',
  'â': 'a',
  'é': 'e',
  'è': 'e',
  'ë': 'e',
  'ê': 'e',
  'í': 'i',
  'ì': 'i',
  'ï': 'i',
  'î': 'i',
  'ó': 'o',
  'ò': 'o',
  'ö': 'o',
  'ô': 'o',
  'ú': 'u',
  'ù': 'u',
  'ü': 'u',
  'û': 'u',
  'ñ': 'n',
};

final _accentPattern = RegExp('[${_accents.keys.join()}]');
final _notAlphanumeric = RegExp('[^a-z0-9]+');
final _leadingInvima = RegExp('^invima');

/// Lowercases [raw], drops accents and reduces everything but letters and
/// digits to single spaces.
String normalizeText(String raw) => raw
    .toLowerCase()
    .replaceAllMapped(_accentPattern, (m) => _accents[m.group(0)]!)
    .replaceAll(_notAlphanumeric, ' ')
    .trim();

/// Reduces a registro sanitario to its letters and digits, without the
/// INVIMA prefix, so spaces, dots and dashes do not matter.
String normalizeRegistro(String raw) =>
    normalizeText(raw).replaceAll(' ', '').replaceFirst(_leadingInvima, '');

const _months = [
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

/// A date in words, for example 12 de marzo de 2027.
String fechaLarga(DateTime date) =>
    '${date.day} de ${_months[date.month - 1]} de ${date.year}';

String? _text(Object? raw) {
  final text = raw?.toString().trim();
  return text == null || text.isEmpty ? null : text;
}

DateTime? _date(Object? raw) {
  final match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})').firstMatch('$raw');
  if (match == null) return null;
  return DateTime(
    int.parse(match.group(1)!),
    int.parse(match.group(2)!),
    int.parse(match.group(3)!),
  );
}

MedicinaEstado _estado(Object? raw) => switch (raw) {
  'vigente' => MedicinaEstado.vigente,
  'vencido' => MedicinaEstado.vencido,
  _ => MedicinaEstado.otro,
};

List<String> _list(Object? raw) =>
    raw is List ? [for (final item in raw) ?_text(item)] : const [];

/// One registro sanitario of the INVIMA catalog.
///
/// The search text is normalized once, when the item is built.
class Medicina extends Equatable {
  Medicina({
    required this.registro,
    required this.producto,
    required this.estado,
    this.titular,
    this.vence,
    this.principios = const [],
    this.forma,
    this.via,
    this.presentaciones = const [],
  }) : _registroNorm = normalizeRegistro(registro),
       _productoNorm = normalizeText(producto),
       _busqueda = ' ${normalizeText('$producto ${principios.join(' ')}')}';

  /// Reads one item of the catalog, or null when it has no registro or name.
  static Medicina? tryFromJson(Object? raw) {
    if (raw is! Map) return null;
    final registro = _text(raw['registro']);
    final producto = _text(raw['producto']);
    if (registro == null || producto == null) return null;
    return Medicina(
      registro: registro,
      producto: producto,
      titular: _text(raw['titular']),
      estado: _estado(raw['estado']),
      vence: _date(raw['vence']),
      principios: _list(raw['principios']),
      forma: _text(raw['forma']),
      via: _text(raw['via']),
      presentaciones: _list(raw['presentaciones']),
    );
  }

  final String registro;
  final String producto;
  final String? titular;
  final MedicinaEstado estado;
  final DateTime? vence;
  final List<String> principios;
  final String? forma;
  final String? via;
  final List<String> presentaciones;
  final String _registroNorm;
  final String _productoNorm;
  final String _busqueda;

  @override
  List<Object?> get props => [
    registro,
    producto,
    titular,
    estado,
    vence,
    principios,
    forma,
    via,
    presentaciones,
  ];
}

/// The matches of one search, best first, and how many there were in all.
class MedicinaSearch extends Equatable {
  const MedicinaSearch(this.items, this.total);

  final List<Medicina> items;
  final int total;

  @override
  List<Object?> get props => [items, total];
}

/// The whole catalog, ready to search without further work per keystroke.
class MedicinaIndex {
  MedicinaIndex(this.items, {this.generado});

  /// Reads the JSON of `GET /v1/medicamentos/catalogo`.
  factory MedicinaIndex.fromJson(Map<String, Object?> json) {
    final raw = json['items'];
    if (raw is! List) throw const FormatException('items missing');
    return MedicinaIndex([
      for (final item in raw) ?Medicina.tryFromJson(item),
    ], generado: _date(json['generado']));
  }

  static const maxResults = 20;

  final List<Medicina> items;
  final DateTime? generado;

  /// Finds products by name or active ingredient (every word, from the start
  /// of a word) or by registro sanitario (spaces, dots and dashes ignored).
  MedicinaSearch search(String raw, {int limit = maxResults}) {
    final text = normalizeText(raw);
    if (text.isEmpty) return const MedicinaSearch([], 0);
    final words = text.split(' ').map((word) => ' $word').toList();
    final registro = normalizeRegistro(raw);
    final byRegistro = registro.length >= 4 && registro.contains(RegExp(r'\d'));
    final found = <(int, Medicina)>[];
    for (final item in items) {
      if (byRegistro && item._registroNorm.contains(registro)) {
        found.add((item._registroNorm == registro ? 0 : 1, item));
      } else if (words.every(item._busqueda.contains)) {
        found.add((item._productoNorm.startsWith(text) ? 2 : 3, item));
      }
    }
    found.sort((a, b) {
      final rank = a.$1.compareTo(b.$1);
      if (rank != 0) return rank;
      final vigente = (a.$2.estado == MedicinaEstado.vigente ? 0 : 1).compareTo(
        b.$2.estado == MedicinaEstado.vigente ? 0 : 1,
      );
      return vigente != 0 ? vigente : a.$2.producto.compareTo(b.$2.producto);
    });
    return MedicinaSearch([
      for (final (_, item) in found.take(limit)) item,
    ], found.length);
  }
}

/// Parses a catalog body, plain or gzip, into a searchable index. A top-level
/// function so it can run in an isolate.
MedicinaIndex parseCatalog(Uint8List bytes) {
  final plain = bytes.length > 2 && bytes[0] == 0x1f && bytes[1] == 0x8b
      ? Uint8List.fromList(gzip.decode(bytes))
      : bytes;
  final json = jsonDecode(utf8.decode(plain));
  if (json is! Map) throw const FormatException('not a catalog');
  return MedicinaIndex.fromJson(json.cast<String, Object?>());
}
