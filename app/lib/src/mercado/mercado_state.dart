import 'package:equatable/equatable.dart';

import 'mercado_copy.dart';
import 'precio_models.dart';

enum MercadoStatus { initial, loading, ready, empty, offline, failure }

const _leidosMaximo = 3;

String _sinTildes(String texto) => texto
    .toLowerCase()
    .replaceAll(RegExp('[áä]'), 'a')
    .replaceAll(RegExp('[éë]'), 'e')
    .replaceAll(RegExp('[íï]'), 'i')
    .replaceAll(RegExp('[óö]'), 'o')
    .replaceAll(RegExp('[úü]'), 'u');

const _rapidosMaximo = 8;

const _basicos = [
  'PAPA',
  'TOMATE',
  'CEBOLLA',
  'ARROZ',
  'PLATANO',
  'PLÁTANO',
  'YUCA',
  'ZANAHORIA',
  'FRIJOL',
  'LENTEJA',
  'HUEVO',
  'BANANO',
  'LIMON',
  'LIMÓN',
  'NARANJA',
];

bool _esBasico(Precio p) {
  final nombre = p.producto.trim().toUpperCase();
  return _basicos.any(nombre.startsWith);
}

List<Precio> _basicosPrimero(Iterable<Precio> items) => [
  ...items.where(_esBasico),
  ...items.where((p) => !_esBasico(p)),
];

/// What the big number block says about the picked product and week.
class LecturaPrecio extends Equatable {
  const LecturaPrecio({
    required this.producto,
    required this.cifra,
    required this.unidad,
    required this.cuando,
    required this.delta,
    required this.variacion,
    required this.indice,
    required this.valores,
  });

  final String producto;
  final String cifra;
  final String unidad;
  final String cuando;
  final String delta;
  final Variacion? variacion;
  final int indice;
  final List<num> valores;

  bool get hayLinea => valores.length >= 2;

  @override
  List<Object?> get props => [
    producto,
    cifra,
    unidad,
    cuando,
    delta,
    variacion,
    indice,
    valores,
  ];
}

class MercadoState extends Equatable {
  const MercadoState({
    this.status = MercadoStatus.initial,
    this.boletin,
    this.query = '',
    this.ahora,
    this.guardado = false,
    this.seleccionado,
    this.semana,
  });

  final MercadoStatus status;
  final Boletin? boletin;
  final String query;
  final DateTime? ahora;
  final bool guardado;
  final String? seleccionado;
  final int? semana;

  static bool _conLinea(Precio p) =>
      p.historia.length >= 2 && (p.libraPrimera != null);

  /// Quick picks: the products with a weekly line, only when there are
  /// at least two to choose between.
  List<Precio> get rapidos {
    final items = _basicosPrimero(
      (boletin?.items ?? const <Precio>[]).where(_conLinea),
    );
    return items.length < 2 ? const [] : items.take(_rapidosMaximo).toList();
  }

  Precio? get elegido {
    final items = boletin?.items ?? const <Precio>[];
    for (final p in items) {
      if (p.producto == seleccionado) return p;
    }
    for (final p in _basicosPrimero(items)) {
      if (_conLinea(p)) return p;
    }
    return null;
  }

  LecturaPrecio? get lectura {
    final p = elegido;
    if (p == null) return null;
    final nombre = nombreProducto(p.producto);
    if (!_conLinea(p)) {
      final cambio = p.cambio;
      return LecturaPrecio(
        producto: nombre,
        cifra: cifraPrecio(p),
        unidad: unidadPrecio(p),
        cuando: cuandoSemana(0),
        delta: cambio == null
            ? ''
            : switch (cambio) {
                Variacion.sube => '▲ Subió esta semana',
                Variacion.baja => '▼ Bajó esta semana',
                Variacion.estable => '= Igual que la semana anterior',
              },
        variacion: cambio,
        indice: 0,
        valores: const [],
      );
    }
    final valores = [for (final h in p.historia) h.libraPrimera];
    final ultimo = valores.length - 1;
    final i = (semana ?? ultimo).clamp(0, ultimo);
    final delta = i == 0 ? null : deltaSemana(valores[i - 1], valores[i]);
    return LecturaPrecio(
      producto: nombre,
      cifra: pesos(valores[i]),
      unidad: 'la libra',
      cuando: cuandoSemana(ultimo - i),
      delta: delta?.texto ?? 'Primera semana de la línea',
      variacion: delta?.variacion,
      indice: i,
      valores: valores,
    );
  }

  List<Precio> get visibles {
    final items = boletin?.items ?? const <Precio>[];
    final buscado = _sinTildes(query);
    if (buscado.isEmpty) return items;
    return [
      for (final p in items)
        if (_sinTildes(p.producto).contains(buscado)) p,
    ];
  }

  String get noMatchMessage => 'No encontramos “$query” en el boletín.';

  String? get fechaTexto {
    final b = boletin;
    final now = ahora;
    if (b == null || now == null) return null;
    return etiquetaFecha(b.fecha, now);
  }

  /// What Escuchar reads for the screen as it is now.
  String get spoken => switch (status) {
    MercadoStatus.initial || MercadoStatus.loading => mercadoLoadingMessage,
    MercadoStatus.empty => mercadoEmptyMessage,
    MercadoStatus.offline => mercadoOfflineMessage,
    MercadoStatus.failure => mercadoFailureMessage,
    MercadoStatus.ready => [
      '$mercadoTitle.',
      if (guardado) mercadoGuardadoMessage,
      ?fechaTexto,
      if (query.isEmpty)
        mercadoPrompt
      else if (visibles.isEmpty)
        noMatchMessage
      else
        ...visibles.take(_leidosMaximo).map(precioHablado),
    ].join(' '),
  };

  MercadoState copyWith({
    MercadoStatus? status,
    Boletin? boletin,
    String? query,
    DateTime? ahora,
    bool? guardado,
    String? seleccionado,
    int? semana,
  }) => MercadoState(
    status: status ?? this.status,
    boletin: boletin ?? this.boletin,
    query: query ?? this.query,
    ahora: ahora ?? this.ahora,
    guardado: guardado ?? this.guardado,
    seleccionado: seleccionado ?? this.seleccionado,
    semana: semana ?? this.semana,
  );

  @override
  List<Object?> get props => [
    status,
    boletin,
    query,
    ahora,
    guardado,
    seleccionado,
    semana,
  ];
}
