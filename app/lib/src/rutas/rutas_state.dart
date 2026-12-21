import 'package:equatable/equatable.dart';

import '../lugares/sitio.dart';
import '../paraderos/geo.dart';
import '../paraderos/paradero.dart';
import 'rutas_models.dart';

/// The end of the trip being typed.
enum RutasCampo { desde, hasta }

/// Where the plan stands when no end is being typed.
enum RutasPaso {
  inicio,
  cargando,
  listo,
  mismoParadero,
  sinRuta,
  sinServicio,
  aPie,
  fueraDeCobertura,
  offline,
  error,
}

class RutasState extends Equatable {
  const RutasState({
    this.disponible = false,
    this.sitios = SitiosEstado.cargando,
    this.recientes = const [],
    this.desde,
    this.desdeSitio,
    this.desdeSigue = true,
    this.persona,
    this.hasta,
    this.hastaSitio,
    this.editando,
    this.texto = '',
    this.encontrados = const [],
    this.paso = RutasPaso.inicio,
    this.opciones = const [],
  });

  /// Whether the planner can open: the stops file is on the phone.
  final bool disponible;

  /// Where the places file stands, for the search copy.
  final SitiosEstado sitios;

  /// The last destinations, most recent first: a stop, or a sitio sent as
  /// its nearest stop.
  final List<LugarEncontrado> recientes;

  /// The stop whose id is sent for «Desde».
  final Paradero? desde;

  /// The sitio «Desde» was chosen as, sent as [desde].
  final Sitio? desdeSitio;

  /// Whether «Desde» still follows the stop Moverme saves.
  final bool desdeSigue;

  /// Where the person is when «Desde» came from the phone's location.
  final GeoPoint? persona;

  /// The stop whose id is sent for «Hasta».
  final Paradero? hasta;

  /// The sitio «Hasta» was chosen as, sent as [hasta].
  final Sitio? hastaSitio;
  final RutasCampo? editando;
  final String texto;
  final List<LugarEncontrado> encontrados;
  final RutasPaso paso;
  final List<RutaOpcion> opciones;

  RutasState copyWith({
    bool? disponible,
    SitiosEstado? sitios,
    List<LugarEncontrado>? recientes,
    Paradero? Function()? desde,
    Sitio? Function()? desdeSitio,
    bool? desdeSigue,
    GeoPoint? Function()? persona,
    Paradero? Function()? hasta,
    Sitio? Function()? hastaSitio,
    RutasCampo? Function()? editando,
    String? texto,
    List<LugarEncontrado>? encontrados,
    RutasPaso? paso,
    List<RutaOpcion>? opciones,
  }) => RutasState(
    disponible: disponible ?? this.disponible,
    sitios: sitios ?? this.sitios,
    recientes: recientes ?? this.recientes,
    desde: desde == null ? this.desde : desde(),
    desdeSitio: desdeSitio == null ? this.desdeSitio : desdeSitio(),
    desdeSigue: desdeSigue ?? this.desdeSigue,
    persona: persona == null ? this.persona : persona(),
    hasta: hasta == null ? this.hasta : hasta(),
    hastaSitio: hastaSitio == null ? this.hastaSitio : hastaSitio(),
    editando: editando == null ? this.editando : editando(),
    texto: texto ?? this.texto,
    encontrados: encontrados ?? this.encontrados,
    paso: paso ?? this.paso,
    opciones: opciones ?? this.opciones,
  );

  @override
  List<Object?> get props => [
    disponible,
    sitios,
    recientes,
    desde,
    desdeSitio,
    desdeSigue,
    persona,
    hasta,
    hastaSitio,
    editando,
    texto,
    encontrados,
    paso,
    opciones,
  ];
}
