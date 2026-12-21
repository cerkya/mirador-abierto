import 'dart:convert';

import 'package:equatable/equatable.dart';
import 'package:flutter/services.dart';

import '../paraderos/geo.dart';

const _conTilde = 'áéíóúüñ';
const _sinTilde = 'aeiouun';

/// [texto] in lower case, without accents and with single spaces, for
/// comparing names the way people type them.
String plegado(String texto) {
  final bajo = texto.toLowerCase().replaceAll(RegExp(r'\s+'), ' ').trim();
  final salida = StringBuffer();
  for (final letra in bajo.split('')) {
    final i = _conTilde.indexOf(letra);
    salida.write(i < 0 ? letra : _sinTilde[i]);
  }
  return salida.toString();
}

/// A Colombian municipality from the DANE DIVIPOLA list.
class Municipio extends Equatable {
  const Municipio({
    required this.codigo,
    required this.nombre,
    required this.departamento,
    this._consulta,
  });

  static const bogota = Municipio(
    codigo: '11001',
    nombre: 'Bogotá, D.C.',
    departamento: 'Bogotá, D.C.',
    consulta: 'Bogotá',
  );

  /// The five-digit DIVIPOLA code.
  final String codigo;

  /// The official name.
  final String nombre;
  final String departamento;
  final String? _consulta;

  /// The name the open data uses for this town, which the Mirador API
  /// matches by prefix.
  String get consulta => _consulta ?? nombre;

  /// `Medellín, Antioquia`, or the name alone when it is the department.
  String get etiqueta => plegado(departamento) == plegado(nombre)
      ? nombre
      : '$nombre, $departamento';

  @override
  List<Object?> get props => [codigo, nombre, departamento, consulta];
}

String _clave(String texto) =>
    plegado(texto.replaceAll(RegExp(r'[^\p{L}\p{N}]+', unicode: true), ' '));

/// Every municipality with the point of its seat.
class Municipios {
  Municipios._(this._entradas);

  /// Reads the `assets/municipios.json` rows: code, name, department,
  /// latitude, longitude and, when the data names it otherwise, its
  /// common name.
  factory Municipios.parse(String json) {
    final filas = jsonDecode(json) as List<Object?>;
    return Municipios._([
      for (final fila in filas.cast<List<Object?>>())
        _Entrada(
          Municipio(
            codigo: fila[0]! as String,
            nombre: fila[1]! as String,
            departamento: fila[2]! as String,
            consulta: fila.length > 5 ? fila[5] as String? : null,
          ),
          GeoPoint((fila[3]! as num).toDouble(), (fila[4]! as num).toDouble()),
        ),
    ]);
  }

  final List<_Entrada> _entradas;

  Iterable<Municipio> get todos => _entradas.map((e) => e.municipio);

  Municipio? porCodigo(String codigo) {
    for (final e in _entradas) {
      if (e.municipio.codigo == codigo) return e.municipio;
    }
    return null;
  }

  /// The towns whose official or common name has every word of [texto] as
  /// the start of one of its words, ignoring accents and case. Exact names
  /// come first, then names that start with [texto].
  List<Municipio> buscar(String texto, {int limite = 30}) {
    final buscado = _clave(texto);
    if (buscado.isEmpty) return const [];
    final partes = buscado.split(' ');
    final encontrados = <(int, _Entrada)>[];
    for (final e in _entradas) {
      final rango = e.rango(buscado, partes);
      if (rango != null) encontrados.add((rango, e));
    }
    encontrados.sort((a, b) {
      final porRango = a.$1.compareTo(b.$1);
      if (porRango != 0) return porRango;
      return a.$2.orden.compareTo(b.$2.orden);
    });
    return [for (final (_, e) in encontrados.take(limite)) e.municipio];
  }

  /// The town whose seat is nearest to [punto].
  Municipio cercano(GeoPoint punto) => _masCercana(punto, _entradas)!.municipio;

  /// Of the towns with DIVIPOLA [codigos], the one whose seat is nearest to
  /// the seat of the town [codigo]; null when either is unknown.
  Municipio? cercanoEntre(String codigo, Iterable<String> codigos) {
    final buscados = codigos.toSet();
    _Entrada? desde;
    for (final e in _entradas) {
      if (e.municipio.codigo == codigo) desde = e;
    }
    if (desde == null) return null;
    return _masCercana(desde.sede, [
      for (final e in _entradas)
        if (buscados.contains(e.municipio.codigo)) e,
    ])?.municipio;
  }

  static _Entrada? _masCercana(GeoPoint punto, Iterable<_Entrada> entradas) {
    _Entrada? mejor;
    var distancia = double.infinity;
    for (final e in entradas) {
      final d = haversineMeters(punto, e.sede);
      if (d < distancia) {
        mejor = e;
        distancia = d;
      }
    }
    return mejor;
  }
}

class _Entrada {
  _Entrada(this.municipio, this.sede)
    : _nombres = {_clave(municipio.nombre), _clave(municipio.consulta)},
      orden = plegado(municipio.etiqueta);

  final Municipio municipio;
  final GeoPoint sede;
  final Set<String> _nombres;
  final String orden;

  int? rango(String buscado, List<String> partes) {
    if (_nombres.contains(buscado)) return 0;
    if (_nombres.any((n) => n.startsWith(buscado))) return 1;
    final palabras = {for (final n in _nombres) ...n.split(' ')};
    final todas = partes.every((p) => palabras.any((w) => w.startsWith(p)));
    return todas ? 2 : null;
  }
}

/// Where the list of municipalities comes from.
abstract interface class MunicipiosCatalog {
  Future<Municipios> cargar();
}

/// Reads the list shipped in `assets/municipios.json` once.
class AssetMunicipiosCatalog implements MunicipiosCatalog {
  AssetMunicipiosCatalog(this._bundle);

  final AssetBundle _bundle;
  Future<Municipios>? _cargados;

  @override
  Future<Municipios> cargar() => _cargados ??= _leer();

  Future<Municipios> _leer() async {
    final datos = await _bundle.load('assets/municipios.json');
    return Municipios.parse(utf8.decode(datos.buffer.asUint8List()));
  }
}
