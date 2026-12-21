import 'package:equatable/equatable.dart';

/// The public site that serves the share pages, the same host as the API.
const miradorWebBase = 'https://api-mirador.cerkya.com';

final _idContrato = RegExp(r'^CO1\.PCCNTR\.\d{1,12}$');
final _nitEmpresa = RegExp(r'^[89]\d{8}$');
final _dia = RegExp(r'^\d{4}-\d{2}-\d{2}$');
final _anio = RegExp(r'^\d{4}$');
final _letras = RegExp(r'\p{L}', unicode: true);

/// A result of Mirador that a link can point to. Links carry public ids only.
sealed class MiradorLink extends Equatable {
  const MiradorLink();

  List<String> get _segments;

  /// The public web page of this result.
  Uri get uri =>
      Uri.parse(miradorWebBase).replace(pathSegments: ['ver', ..._segments]);

  /// Reads a shared page address, a `mirador://abrir/ver/...` link or a bare
  /// `/ver/...` route. Anything else is null.
  static MiradorLink? parse(String link) {
    final Uri parsed;
    try {
      parsed = Uri.parse(link);
    } on FormatException {
      return null;
    }
    if (parsed.hasScheme && !_fromMirador(parsed)) return null;
    final List<String> segments;
    try {
      segments = parsed.pathSegments;
    } on ArgumentError {
      return null;
    }
    return switch (segments) {
      ['ver', 'obra', final id] when _idContrato.hasMatch(id) => ObraLink(id),
      ['ver', 'empresa', final nit] when _nitEmpresa.hasMatch(nit) =>
        EmpresaLink(nit),
      ['ver', 'precios', final dia] => _precios(dia),
      ['ver', 'plata', final ciudad, final anio]
          when _anio.hasMatch(anio) &&
              _letras.allMatches(ciudad).length >= 3 &&
              ciudad.trim().length <= 60 =>
        PlataLink(ciudad.trim(), int.parse(anio)),
      _ => null,
    };
  }

  static bool _fromMirador(Uri uri) {
    final web = Uri.parse(miradorWebBase);
    return (uri.scheme == web.scheme && uri.host == web.host) ||
        (uri.scheme == 'mirador' && uri.host == 'abrir');
  }

  static PreciosLink? _precios(String dia) {
    if (!_dia.hasMatch(dia)) return null;
    final fecha = DateTime.tryParse(dia);
    if (fecha == null || _fechaDe(fecha) != dia) return null;
    return PreciosLink(fecha);
  }
}

String _fechaDe(DateTime fecha) =>
    '${fecha.year.toString().padLeft(4, '0')}-'
    '${fecha.month.toString().padLeft(2, '0')}-'
    '${fecha.day.toString().padLeft(2, '0')}';

/// A public work, by its SECOP contract id.
class ObraLink extends MiradorLink {
  const ObraLink(this.id);

  final String id;

  @override
  List<String> get _segments => ['obra', id];

  @override
  List<Object?> get props => [id];
}

/// A company check, by its NIT without the check digit.
class EmpresaLink extends MiradorLink {
  const EmpresaLink(this.nit);

  final String nit;

  @override
  List<String> get _segments => ['empresa', nit];

  @override
  List<Object?> get props => [nit];
}

/// The Corabastos bulletin of a day.
class PreciosLink extends MiradorLink {
  PreciosLink(DateTime fecha)
    : fecha = DateTime(fecha.year, fecha.month, fecha.day);

  final DateTime fecha;

  @override
  List<String> get _segments => ['precios', _fechaDe(fecha)];

  @override
  List<Object?> get props => [fecha];
}

/// What the local entities of a town contracted in a year.
class PlataLink extends MiradorLink {
  const PlataLink(this.ciudad, this.anio);

  final String ciudad;
  final int anio;

  @override
  List<String> get _segments => ['plata', ciudad, '$anio'];

  @override
  List<Object?> get props => [ciudad, anio];
}
