import 'package:equatable/equatable.dart';

enum Variacion { sube, baja, estable }

/// One weekly first-quality price per libra.
class PuntoPrecio extends Equatable {
  const PuntoPrecio({required this.fecha, required this.libraPrimera});

  static PuntoPrecio? fromJson(Object? json) {
    if (json is! Map) return null;
    final fecha = DateTime.tryParse(json['fecha'] as String? ?? '');
    final libra = json['libraPrimera'];
    if (fecha == null || libra is! num) return null;
    return PuntoPrecio(fecha: fecha, libraPrimera: libra);
  }

  final DateTime fecha;
  final num libraPrimera;

  @override
  List<Object?> get props => [fecha, libraPrimera];
}

class Precio extends Equatable {
  const Precio({
    required this.producto,
    required this.presentacion,
    required this.cantidad,
    required this.precioExtra,
    required this.precioPrimera,
    required this.libraExtra,
    required this.libraPrimera,
    required this.variacion,
    this.historia = const [],
  });

  factory Precio.fromJson(Map<String, Object?> json) => Precio(
    producto: json['producto'] as String? ?? '',
    presentacion: json['presentacion'] as String? ?? '',
    cantidad: (json['cantidad'] as num?) ?? 1,
    precioExtra: json['precioExtra'] as num?,
    precioPrimera: json['precioPrimera'] as num?,
    libraExtra: json['libraExtra'] as num?,
    libraPrimera: json['libraPrimera'] as num?,
    variacion: Variacion.values.asNameMap()[json['variacion']],
    historia: switch (json['historia']) {
      final List<Object?> puntos => [
        for (final punto in puntos) ?PuntoPrecio.fromJson(punto),
      ],
      _ => const [],
    },
  );

  final String producto;
  final String presentacion;
  final num cantidad;
  final num? precioExtra;
  final num? precioPrimera;
  final num? libraExtra;
  final num? libraPrimera;
  final Variacion? variacion;

  /// Weekly points, oldest first. Empty when the server sent none.
  final List<PuntoPrecio> historia;

  /// The change between the last two weekly points, or the bulletin's own
  /// `variacion` when there are fewer than two.
  Variacion? get cambio {
    if (historia.length < 2) return variacion;
    final antes = historia[historia.length - 2].libraPrimera;
    final ahora = historia.last.libraPrimera;
    if (ahora > antes) return Variacion.sube;
    if (ahora < antes) return Variacion.baja;
    return Variacion.estable;
  }

  @override
  List<Object?> get props => [
    producto,
    presentacion,
    cantidad,
    precioExtra,
    precioPrimera,
    libraExtra,
    libraPrimera,
    variacion,
    historia,
  ];
}

class Boletin extends Equatable {
  const Boletin({required this.fecha, required this.items});

  /// The bulletin from `GET /v1/precios`, or null before the first import.
  static Boletin? fromJson(Map<String, Object?> json) {
    final fecha = DateTime.tryParse(json['fecha'] as String? ?? '');
    final items = json['items'];
    if (fecha == null || items is! List) return null;
    return Boletin(
      fecha: fecha,
      items: [
        for (final item in items)
          if (item is Map) Precio.fromJson(item.cast<String, Object?>()),
      ],
    );
  }

  final DateTime fecha;
  final List<Precio> items;

  @override
  List<Object?> get props => [fecha, items];
}
