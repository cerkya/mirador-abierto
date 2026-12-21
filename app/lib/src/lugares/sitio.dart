import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:equatable/equatable.dart';

import '../paraderos/geo.dart';
import '../paraderos/texto_busqueda.dart';

/// A row of the places file: a university, hospital, barrio or other place
/// a person names as a destination. The screen calls it «lugar».
class Sitio extends Equatable {
  const Sitio({
    required this.id,
    required this.nombre,
    required this.tipo,
    required this.punto,
    this.radio,
    this.alias = const [],
  });

  final String id;
  final String nombre;

  /// The `tipo` on the wire, kept as sent so an unknown one still shows.
  final String tipo;
  final GeoPoint punto;

  /// Metres from [punto] that are already inside the place, for big sites.
  final int? radio;
  final List<String> alias;

  /// Whether the place is an area a person is in once at any stop of it.
  bool get esZona => tipo == 'barrio' || tipo == 'localidad';

  /// How the place ranks among sitios of the same match: 1 the places people
  /// travel to most, 2 barrios and localidades, 3 the rest.
  int get peso => _pesoUno.contains(tipo)
      ? 1
      : esZona
      ? 2
      : 3;

  /// The walk from a stop [metros] away in a straight line: minus [radio],
  /// never below 0, and always 0 for a barrio or localidad.
  double caminata(double metros) =>
      esZona ? 0 : math.max(0, metros - (radio ?? 0));

  @override
  List<Object?> get props => [id, nombre, tipo, punto, radio, alias];
}

const _pesoUno = {
  'universidad',
  'hospital',
  'centro_comercial',
  'terminal',
  'aeropuerto',
  'estadio',
  'eventos',
  'parque',
  'museo',
  'interes',
};

/// Where the places file stands on the phone, for the planner's copy.
///
/// [cargando]: no copy yet and the first download has not given up, so the
/// planner says nothing about places. [listo]: a copy is on the phone, even
/// a stale one. [sinDatos]: no copy, and the last download failed or the
/// phone was offline. Whoever keeps the file feeds it next to the index; a
/// non-null index always counts as [listo].
enum SitiosEstado { cargando, listo, sinDatos }

/// The places file as it is on the phone.
class SitiosIndex {
  const SitiosIndex({required this.sitios, this.generado});

  final DateTime? generado;
  final List<Sitio> sitios;

  /// The sitios whose name, or one of whose aliases, has a word starting
  /// with each of the folded [palabras]: exact name first, then names that
  /// start with the text, then by [Sitio.peso], shorter name, and id.
  List<Sitio> buscar(List<String> palabras) {
    if (palabras.isEmpty) return const [];
    final texto = palabras.join(' ');
    final buscador = _buscadores[this] ??= _BuscadorSitios(sitios);
    final ranked = <(int, int, int, Sitio)>[];
    for (var i = 0; i < sitios.length; i++) {
      final textos = buscador.textos[i];
      final hit = textos.any(
        (words) => palabras.every((p) => words.any((w) => w.startsWith(p))),
      );
      if (!hit) continue;
      final nombre = buscador.nombres[i];
      final rank = nombre == texto
          ? 0
          : nombre.startsWith(texto)
          ? 1
          : 2;
      ranked.add((rank, sitios[i].peso, nombre.length, sitios[i]));
    }
    ranked.sort((a, b) {
      final byRank = a.$1.compareTo(b.$1);
      if (byRank != 0) return byRank;
      final byPeso = a.$2.compareTo(b.$2);
      if (byPeso != 0) return byPeso;
      final byLength = a.$3.compareTo(b.$3);
      return byLength != 0 ? byLength : a.$4.id.compareTo(b.$4.id);
    });
    return [for (final r in ranked) r.$4];
  }
}

final _buscadores = Expando<_BuscadorSitios>('buscarSitios');

class _BuscadorSitios {
  _BuscadorSitios(List<Sitio> sitios)
    : nombres = [for (final s in sitios) textWords(s.nombre).join(' ')],
      textos = [
        for (final s in sitios)
          [textWords(s.nombre), for (final a in s.alias) textWords(a)],
      ];

  final List<String> nombres;
  final List<List<List<String>>> textos;
}

/// Reads the `GET /v1/lugares` body. Entries it cannot place are skipped;
/// anything that is not the file throws a [FormatException].
Future<SitiosIndex> parseSitios(Uint8List bytes) async {
  final json = jsonDecode(utf8.decode(bytes));
  if (json is! Map || json['lugares'] is! List) {
    throw const FormatException('not a places file');
  }
  final generado = json['generado'];
  return SitiosIndex(
    generado: generado is String ? DateTime.tryParse(generado)?.toUtc() : null,
    sitios: [
      for (final raw in json['lugares'] as List)
        if (_sitio(raw) case final Sitio s) s,
    ],
  );
}

Sitio? _sitio(Object? raw) {
  if (raw is! Map) return null;
  final id = raw['id'];
  final nombre = raw['nombre'];
  final tipo = raw['tipo'];
  final lat = raw['lat'];
  final lon = raw['lon'];
  if (id is! String || id.isEmpty) return null;
  if (nombre is! String || nombre.trim().isEmpty) return null;
  if (lat is! num || lon is! num) return null;
  if (!lat.isFinite || !lon.isFinite) return null;
  if (lat.abs() > 90 || lon.abs() > 180) return null;
  final radio = raw['radio'];
  final alias = raw['alias'];
  return Sitio(
    id: id,
    nombre: nombre.trim(),
    tipo: tipo is String ? tipo : '',
    punto: GeoPoint(lat.toDouble(), lon.toDouble()),
    radio: radio is num && radio.isFinite && radio > 0 ? radio.round() : null,
    alias: alias is List
        ? [
            for (final a in alias)
              if (a is String && a.trim().isNotEmpty) a.trim(),
          ]
        : const [],
  );
}
