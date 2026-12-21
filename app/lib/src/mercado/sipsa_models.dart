import 'package:equatable/equatable.dart';

String _texto(Object? valor) => valor is String ? valor : '';

/// One wholesale market the DANE SIPSA reports, from
/// `GET /v1/precios/sipsa/mercados`.
class MercadoSipsa extends Equatable {
  const MercadoSipsa({
    required this.municipioId,
    required this.fuente,
    required this.fecha,
  });

  static MercadoSipsa? fromJson(Object? json) {
    if (json is! Map) return null;
    final municipioId = json['municipioId'];
    final fecha = DateTime.tryParse(_texto(json['fecha']));
    if (municipioId is! String || fecha == null) return null;
    return MercadoSipsa(
      municipioId: municipioId,
      fuente: _texto(json['fuente']),
      fecha: fecha,
    );
  }

  /// The DIVIPOLA code of the market's town.
  final String municipioId;

  /// The market's name, as DANE writes it.
  final String fuente;

  /// The latest day with prices.
  final DateTime fecha;

  @override
  List<Object?> get props => [municipioId, fuente, fecha];
}

/// One product's wholesale price per kilo.
class ProductoSipsa extends Equatable {
  const ProductoSipsa({
    required this.articulo,
    required this.grupo,
    required this.minimoKg,
    required this.maximoKg,
    required this.promedioKg,
  });

  static ProductoSipsa? fromJson(Object? json) {
    if (json is! Map) return null;
    final promedio = json['promedioKg'];
    final articulo = _texto(json['articulo']).trim();
    if (promedio is! num || articulo.isEmpty) return null;
    return ProductoSipsa(
      articulo: articulo,
      grupo: _texto(json['grupo']),
      minimoKg: json['minimoKg'] is num ? json['minimoKg']! as num : null,
      maximoKg: json['maximoKg'] is num ? json['maximoKg']! as num : null,
      promedioKg: promedio,
    );
  }

  final String articulo;
  final String grupo;
  final num? minimoKg;
  final num? maximoKg;
  final num promedioKg;

  @override
  List<Object?> get props => [articulo, grupo, minimoKg, maximoKg, promedioKg];
}

/// One market's latest day of prices.
class PlazaSipsa extends Equatable {
  const PlazaSipsa({
    required this.fuenteId,
    required this.fuente,
    required this.fecha,
    required this.items,
  });

  static PlazaSipsa? fromJson(Object? json) {
    if (json is! Map) return null;
    final fecha = DateTime.tryParse(_texto(json['fecha']));
    final items = json['items'];
    if (fecha == null || items is! List) return null;
    return PlazaSipsa(
      fuenteId: json['fuenteId'] is int ? json['fuenteId']! as int : 0,
      fuente: _texto(json['fuente']),
      fecha: fecha,
      items: [for (final item in items) ?ProductoSipsa.fromJson(item)],
    );
  }

  final int fuenteId;
  final String fuente;
  final DateTime fecha;
  final List<ProductoSipsa> items;

  /// This market with only [items].
  PlazaSipsa con(List<ProductoSipsa> items) => PlazaSipsa(
    fuenteId: fuenteId,
    fuente: fuente,
    fecha: fecha,
    items: items,
  );

  @override
  List<Object?> get props => [fuenteId, fuente, fecha, items];
}

/// A town's SIPSA prices, from `GET /v1/precios/sipsa?municipio=`.
class PreciosSipsa extends Equatable {
  const PreciosSipsa({required this.municipioId, required this.mercados});

  static PreciosSipsa? fromJson(Object? json) {
    if (json is! Map) return null;
    final municipioId = json['municipioId'];
    final mercados = json['mercados'];
    if (municipioId is! String || mercados is! List) return null;
    return PreciosSipsa(
      municipioId: municipioId,
      mercados: [for (final m in mercados) ?PlazaSipsa.fromJson(m)],
    );
  }

  /// The DIVIPOLA code of the town.
  final String municipioId;
  final List<PlazaSipsa> mercados;

  @override
  List<Object?> get props => [municipioId, mercados];
}
