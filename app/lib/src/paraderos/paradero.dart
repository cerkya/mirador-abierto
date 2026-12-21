import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:equatable/equatable.dart';

import '../lugares/sitio.dart';
import 'geo.dart';
import 'texto_busqueda.dart';

enum ParaderoTipo {
  troncal('Troncal', 'troncal'),
  zonal('Zonal', 'zonal'),
  otro('Otro', 'otro');

  const ParaderoTipo(this.label, this.spoken);

  final String label;
  final String spoken;
}

/// A TransMilenio station or SITP stop.
class Paradero extends Equatable {
  const Paradero({
    required this.id,
    required this.nombre,
    required this.tipo,
    required this.punto,
    this.direccion,
  });

  final String id;
  final String nombre;
  final ParaderoTipo tipo;
  final GeoPoint punto;
  final String? direccion;

  @override
  List<Object?> get props => [id, nombre, tipo, punto, direccion];
}

/// A stop with how far it is from where the person is.
class ParaderoCerca extends Equatable {
  const ParaderoCerca(this.paradero, this.metros);

  final Paradero paradero;
  final double metros;

  int get minutosCaminando => walkingMinutes(metros);

  String get distancia => distanceText(metros);

  @override
  List<Object?> get props => [paradero, metros];
}

/// The stops file as it is on the phone.
class ParaderosIndex {
  const ParaderosIndex({required this.paraderos, this.generado});

  final DateTime? generado;
  final List<Paradero> paraderos;

  /// The [count] stops closest to [origin], nearest first. [excludeId] leaves
  /// one stop out, for a search that starts at that stop.
  List<ParaderoCerca> nearest(
    GeoPoint origin, {
    int count = 5,
    String? excludeId,
  }) {
    final found = <ParaderoCerca>[
      for (final p in paraderos)
        if (p.id != excludeId)
          ParaderoCerca(p, haversineMeters(origin, p.punto)),
    ];
    found.sort((a, b) {
      final byDistance = a.metros.compareTo(b.metros);
      return byDistance != 0
          ? byDistance
          : a.paradero.id.compareTo(b.paradero.id);
    });
    return found.take(count).toList();
  }

  /// Troncal stations whose name or address has every word of [query],
  /// names that start with the text first.
  List<Paradero> searchStations(String query, {int limit = 8}) {
    final folded = foldText(query);
    if (folded.isEmpty) return const [];
    final words = folded.split(' ');
    final ranked = <(int, String, Paradero)>[];
    for (final p in paraderos) {
      if (p.tipo != ParaderoTipo.troncal) continue;
      final name = foldText(p.nombre);
      final all = '$name ${foldText(p.direccion ?? '')}';
      if (!words.every(all.contains)) continue;
      final rank = name.startsWith(folded)
          ? 0
          : words.every(name.contains)
          ? 1
          : 2;
      ranked.add((rank, name, p));
    }
    ranked.sort((a, b) {
      final byRank = a.$1.compareTo(b.$1);
      return byRank != 0 ? byRank : a.$2.compareTo(b.$2);
    });
    return [for (final r in ranked.take(limit)) r.$3];
  }

  /// Stations and stops whose name or address has a word starting with each
  /// typed word, street words read as the file's abbreviations. Twins are one
  /// place sent by their lowest id; stations come first, at most [limit].
  ///
  /// With [sitios], matching places come between the stations and the zonal
  /// stops, each sent as its nearest stop ([lugarDeSitio]). When stops and
  /// sitios both match, sitios and stations each take at most half the rows
  /// and zonal stops fill the rest. A sitio named as a listed stop within
  /// [gemelosMetros] is that stop and is not listed.
  List<LugarEncontrado> searchPlaces(
    String query, {
    int limit = 8,
    SitiosIndex? sitios,
  }) {
    final typed = [
      for (final w in textWords(query))
        if (w != 'con') w,
    ];
    if (typed.isEmpty) return const [];
    final buscador = _buscadores[this] ??= _Buscador(paraderos);
    final best = <int, int>{};
    for (var i = 0; i < paraderos.length; i++) {
      final words = buscador.words[i];
      if (!typed.every((t) => words.all.any((w) => startsWord(t, w)))) {
        continue;
      }
      final byName = typed.every(
        (t) => words.name.any((w) => startsWord(t, w)),
      );
      final group = buscador.group[i];
      final rank = byName ? 0 : 1;
      if ((best[group] ?? 2) > rank) best[group] = rank;
    }
    final ranked = [
      for (final e in best.entries)
        (
          e.value,
          buscador.groups[e.key],
          buscador.names[buscador.groups[e.key].first],
        ),
    ];
    ranked.sort((a, b) {
      final ra = paraderos[a.$2.first];
      final rb = paraderos[b.$2.first];
      final byType = ra.tipo.index.compareTo(rb.tipo.index);
      if (byType != 0) return byType;
      final byRank = a.$1.compareTo(b.$1);
      if (byRank != 0) return byRank;
      final byName = a.$3.compareTo(b.$3);
      return byName != 0 ? byName : ra.id.compareTo(rb.id);
    });
    final filas = [
      for (final r in ranked)
        LugarEncontrado(paraderos[r.$2.first], cuantos: r.$2.length),
    ];
    final candidatos = sitios?.buscar(typed) ?? const <Sitio>[];
    if (candidatos.isEmpty) return filas.take(limit).toList();
    int? gemelo(Sitio sitio) {
      final nombre = foldText(sitio.nombre);
      for (var j = 0; j < ranked.length; j++) {
        if (ranked[j].$3 != nombre) continue;
        final cerca = ranked[j].$2.any(
          (i) =>
              haversineMeters(paraderos[i].punto, sitio.punto) <= gemelosMetros,
        );
        if (cerca) return j;
      }
      return null;
    }

    final hallados = <(LugarEncontrado, int?)>[];
    var sueltos = 0;
    for (final sitio in candidatos) {
      if (sueltos >= limit) break;
      final fila = lugarDeSitio(sitio);
      if (fila == null) continue;
      final j = gemelo(sitio);
      hallados.add((fila, j));
      if (j == null || j >= limit) sueltos++;
    }
    final mitad = limit ~/ 2;
    final cuantasEstaciones = filas
        .takeWhile((f) => f.paradero.tipo == ParaderoTipo.troncal)
        .length;
    final estaciones = math.min(cuantasEstaciones, mitad);
    final zonales = filas.length - cuantasEstaciones;
    final tope = filas.isEmpty ? limit : mitad;
    List<LugarEncontrado> visibles(int listadas) => [
      for (final h in hallados)
        if (h.$2 == null ||
            (h.$2! >= estaciones && h.$2! < cuantasEstaciones) ||
            h.$2! >= cuantasEstaciones + listadas)
          h.$1,
    ];
    int conZonales(int listadas) => math.min(
      zonales,
      limit - estaciones - math.min(tope, visibles(listadas).length),
    );
    var listadas = conZonales(0);
    while (conZonales(listadas) != listadas) {
      listadas = conZonales(listadas);
    }
    final todos = visibles(listadas);
    final conSitios = limit - estaciones - listadas;
    final lugares = todos.take(math.max(tope, conSitios)).toList();
    if (lugares.isEmpty) return filas.take(limit).toList();
    final masEstaciones = math.min(
      cuantasEstaciones - estaciones,
      limit - estaciones - lugares.length - listadas,
    );
    final enLista = estaciones + masEstaciones;
    return [
      ...filas.take(enLista),
      for (final h in hallados)
        if (lugares.contains(h.$1) &&
            (h.$2 == null || h.$2! >= enLista || h.$2! < estaciones))
          h.$1,
      ...filas.skip(cuantasEstaciones).take(listadas),
    ];
  }

  /// The stop a chosen [sitio] is sent as: the nearest one, with the walk of
  /// [Sitio.caminata] as [LugarEncontrado.metros]. Null when no stop stands
  /// within [alcanceMetros] of the sitio.
  LugarEncontrado? lugarDeSitio(Sitio sitio) {
    final cache = _cercanos[this] ??= Map.identity();
    if (cache.containsKey(sitio)) return cache[sitio];
    final cerca = nearest(sitio.punto, count: 1);
    final fila = cerca.isEmpty || cerca.single.metros > alcanceMetros
        ? null
        : LugarEncontrado(
            cerca.single.paradero,
            sitio: sitio,
            metros: sitio.caminata(cerca.single.metros),
          );
    return cache[sitio] = fila;
  }
}

final _cercanos = Expando<Map<Sitio, LugarEncontrado?>>('lugarDeSitio');

final _buscadores = Expando<_Buscador>('searchPlaces');

class _Buscador {
  _Buscador(List<Paradero> paraderos)
    : names = [for (final p in paraderos) foldText(p.nombre)],
      words = [
        for (final p in paraderos)
          (
            name: textWords(p.nombre),
            all: [...textWords(p.nombre), ...textWords(p.direccion ?? '')],
          ),
      ],
      group = List.filled(paraderos.length, 0) {
    final byName = <String, List<int>>{};
    for (var i = 0; i < paraderos.length; i++) {
      (byName[names[i]] ??= []).add(i);
    }
    for (final same in byName.values) {
      same.sort((a, b) => paraderos[a].id.compareTo(paraderos[b].id));
      final mine = <int>[];
      for (final i in same) {
        final twin = mine.where(
          (g) =>
              haversineMeters(
                paraderos[groups[g].first].punto,
                paraderos[i].punto,
              ) <=
              gemelosMetros,
        );
        if (twin.isEmpty) {
          groups.add([i]);
          mine.add(groups.length - 1);
          group[i] = groups.length - 1;
        } else {
          groups[twin.first].add(i);
          group[i] = twin.first;
        }
      }
    }
  }

  final List<String> names;
  final List<({List<String> name, List<String> all})> words;
  final List<int> group;
  final groups = <List<int>>[];
}

/// A place the search found: [paradero] is the twin whose id is sent, and
/// [cuantos] how many stops of that name stand within [gemelosMetros]. For a
/// [sitio], [paradero] is its nearest stop and [metros] the walk from it.
class LugarEncontrado extends Equatable {
  const LugarEncontrado(
    this.paradero, {
    this.cuantos = 1,
    this.sitio,
    this.metros = 0,
  });

  final Paradero paradero;
  final int cuantos;
  final Sitio? sitio;
  final double metros;

  /// Minutes on foot from [paradero] to the sitio, only when the walk is
  /// over [caminataVisibleMetros].
  int? get minutosAPie =>
      metros > caminataVisibleMetros ? walkingMinutes(metros) : null;

  /// Whether the walk is over [lejosMetros], said before the person chooses.
  bool get lejos => metros > lejosMetros;

  @override
  List<Object?> get props => [paradero, cuantos, sitio, metros];
}

/// A walk this short shows no minutes: 2 minutes at 80 m a minute.
const caminataVisibleMetros = 160.0;

/// A walk longer than this, 15 minutes, marks a sitio's row as far.
const lejosMetros = 1200.0;

/// A sitio with no stop this close in a straight line is not listed.
const alcanceMetros = 2000.0;

/// How close two stops of the same name must be to count as one place.
const gemelosMetros = 300.0;

/// Whether [a] and [b] are the same place: one stop, or the same name on
/// either side of the road within [gemelosMetros].
bool sonGemelos(Paradero a, Paradero b) =>
    a.id == b.id ||
    (foldText(a.nombre) == foldText(b.nombre) &&
        haversineMeters(a.punto, b.punto) <= gemelosMetros);

/// Reads the `GET /v1/paraderos` body. Entries it cannot place are skipped;
/// anything that is not the file throws a [FormatException].
Future<ParaderosIndex> parseParaderos(Uint8List bytes) async {
  final json = jsonDecode(utf8.decode(bytes));
  if (json is! Map || json['paraderos'] is! List) {
    throw const FormatException('not a stops file');
  }
  final generado = json['generado'];
  return ParaderosIndex(
    generado: generado is String ? DateTime.tryParse(generado)?.toUtc() : null,
    paraderos: [
      for (final raw in json['paraderos'] as List)
        if (_paradero(raw) case final Paradero p) p,
    ],
  );
}

Paradero? _paradero(Object? raw) {
  if (raw is! Map) return null;
  final id = raw['id'];
  final nombre = raw['nombre'];
  final lat = raw['lat'];
  final lon = raw['lon'];
  if (id is! String || id.isEmpty) return null;
  if (nombre is! String || nombre.trim().isEmpty) return null;
  if (lat is! num || lon is! num) return null;
  if (!lat.isFinite || !lon.isFinite) return null;
  if (lat.abs() > 90 || lon.abs() > 180) return null;
  final direccion = raw['direccion'];
  return Paradero(
    id: id,
    nombre: nombre.trim(),
    tipo: ParaderoTipo.values.firstWhere(
      (t) => t.spoken == raw['tipo'],
      orElse: () => ParaderoTipo.otro,
    ),
    punto: GeoPoint(lat.toDouble(), lon.toDouble()),
    direccion: direccion is String && direccion.trim().isNotEmpty
        ? direccion.trim()
        : null,
  );
}
