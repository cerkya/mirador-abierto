import 'package:equatable/equatable.dart';

/// A public work contract from SECOP II, as the Obras screen shows it.
class Obra extends Equatable {
  const Obra({
    required this.id,
    required this.objeto,
    this.entidad,
    this.ciudad,
    this.departamento,
    this.estado,
    this.valor,
    this.pagado,
    this.inicio,
    this.fin,
    this.contratista,
    this.url,
  });

  final String id;
  final String objeto;
  final String? entidad;
  final String? ciudad;
  final String? departamento;
  final String? estado;
  final int? valor;
  final int? pagado;
  final String? inicio;
  final String? fin;
  final String? contratista;
  final String? url;

  /// The share of the value already paid, from 0 to 100.
  int? get porcentajePagado {
    final total = valor;
    final pago = pagado;
    if (total == null || pago == null || total <= 0) return null;
    return (pago * 100 / total).clamp(0, 100).round();
  }

  static Obra? tryFromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id'];
    final objeto = raw['objeto'];
    if (id is! String || objeto is! String || objeto.isEmpty) return null;
    String? texto(String key) => switch (raw[key]) {
      final String v when v.isNotEmpty => v,
      _ => null,
    };
    int? monto(String key) => switch (raw[key]) {
      final num v when v >= 0 => v.round(),
      _ => null,
    };
    return Obra(
      id: id,
      objeto: objeto,
      entidad: texto('entidad'),
      ciudad: texto('ciudad'),
      departamento: texto('departamento'),
      estado: texto('estado'),
      valor: monto('valor'),
      pagado: monto('pagado'),
      inicio: texto('inicio'),
      fin: texto('fin'),
      contratista: texto('contratista'),
      url: texto('url'),
    );
  }

  Map<String, Object> toJson() => {
    'id': id,
    'objeto': objeto,
    'entidad': ?entidad,
    'ciudad': ?ciudad,
    'departamento': ?departamento,
    'estado': ?estado,
    'valor': ?valor,
    'pagado': ?pagado,
    'inicio': ?inicio,
    'fin': ?fin,
    'contratista': ?contratista,
    'url': ?url,
  };

  @override
  List<Object?> get props => [
    id,
    objeto,
    entidad,
    ciudad,
    departamento,
    estado,
    valor,
    pagado,
    inicio,
    fin,
    contratista,
    url,
  ];
}
