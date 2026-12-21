import '../lugares/sitio.dart';
import '../paraderos/geo.dart';
import '../paraderos/paradero.dart';
import '../paraderos/paraderos_state.dart';
import '../paraderos/salidas_models.dart';
import 'rutas_models.dart';
import 'rutas_state.dart';
import 'rutas_vista.dart';

const dondeVas = '¿A dónde vas?';
const dondeVasCampo = 'Lugar, estación o paradero';
const rutasDesde = 'Desde';
const rutasHasta = 'Hasta';
const rutasPrivacidad =
    'Lo que escribes se queda en tu teléfono. Solo enviamos el código de '
    'dos paraderos: si eliges un lugar, el del paradero más cercano.';
const rutasRecientes = 'Recientes';
const rutasBorrarRecientes = 'Borrar recientes';
const rutasBuscarVacio =
    'Escribe una estación, un paradero o un cruce. Por ejemplo: Portal Norte, '
    'o calle 72 con 11.';
const rutasBuscarVacioLugares =
    'Escribe un lugar, una estación, un paradero o un cruce. Por ejemplo: '
    'Hospital San Ignacio, Portal Norte, o calle 72 con 11.';
const rutasSinLugares =
    'Aún no pudimos bajar la lista de lugares. Con conexión, se baja sola.';
const rutasAtribucionLugares =
    'Lugares: © colaboradores de OpenStreetMap, openstreetmap.org/copyright';
const rutasMismoParadero =
    'Ese es el paradero de donde sales. Elige otro destino.';
const rutasEligeDesde = 'Elige desde dónde sales';
const rutasMasCercano = 'El paradero más cercano a ti';
const rutasBuscandoUbicacion = paraderosLocatingMessage;
const rutasFueraPersona = paraderosOutOfCoverageMessage;
const rutasUsarUbicacion = usarMiUbicacion;
const rutasAbrirAjustes = 'Abrir ajustes';
const rutasCargando = 'Buscando la mejor ruta…';
const rutasSinRuta =
    'No encontramos una ruta en bus entre estos dos paraderos. Prueba con una '
    'estación o un paradero cercano.';
const rutasSinServicio =
    'No vemos buses programados para este viaje a esta hora.';
const rutasNingunaAlcanzable =
    'Los buses de este viaje salen antes de que alcances a llegar al '
    'paradero. Intenta de nuevo en unos minutos.';
const rutasAPie = 'Estos paraderos están cerca. Llegas más rápido caminando.';
const rutasFueraParadero =
    'Todavía no tenemos rutas para este paradero. Prueba con otro cercano.';
const rutasOffline = 'Sin conexión. No pudimos buscar la ruta.';
const rutasError = 'No pudimos buscar la ruta. Intenta en un momento.';
const rutasCambiarDestino = 'Cambiar destino';
const rutasReintentar = salidasRetry;
const rutasIntercambiar = 'Intercambiar origen y destino';
const rutasBorrarTexto = 'Borrar lo escrito';
const rutasLlegaPrimero = 'Llega primero';
const rutasOtrasOpciones = 'Otras opciones';
const rutasHorarios = salidasHorarioNote;
const rutasEscuchar = 'Escuchar';
const rutasParar = 'Parar';

const rutasMismoParaderoLugares =
    'Estos dos lugares quedan junto al mismo paradero. Llegas caminando.';
const rutasSinRutaLugar =
    'No encontramos una ruta en bus para este viaje. Prueba con una '
    'estación o un paradero cercano.';

/// The same-stop message: «{Paradero} queda junto a {lugar}.» when the sitio
/// is in «Desde», «{Lugar} queda junto al paradero de donde sales.» when it is
/// in «Hasta», the two-places one when both are.
String rutasMismoParaderoDe(RutasState state) =>
    switch ((state.desdeSitio, state.hastaSitio)) {
      (null, null) => rutasMismoParadero,
      (Sitio _, Sitio _) => rutasMismoParaderoLugares,
      (final Sitio s, null) when state.hasta != null =>
        '${state.hasta!.nombre} queda junto a ${s.nombre}. Llegas caminando.',
      (final Sitio s, null) || (null, final Sitio s) =>
        '${s.nombre} queda junto al paradero de donde sales. '
            'Llegas caminando.',
    };

/// The no-route message, for a trip with a sitio at either end.
String rutasSinRutaDe(RutasState state) =>
    state.desdeSitio == null && state.hastaSitio == null
    ? rutasSinRuta
    : rutasSinRutaLugar;

/// The walking-wins message, naming «Hasta» when it is a sitio.
String rutasAPieDe(RutasState state) => switch (state.hastaSitio) {
  null => rutasAPie,
  final s => '${s.nombre} está cerca. Llegas más rápido caminando.',
};

/// The out-of-coverage message, naming «Hasta» when it is a sitio.
String rutasFueraDe(RutasState state) => switch (state.hastaSitio) {
  null => rutasFueraParadero,
  final s =>
    'Todavía no tenemos rutas cerca de ${s.nombre}. Prueba con una '
        'estación o un paradero cercano.',
};

/// The help under an empty search: with the places file, it names places;
/// without it, the stops text, and when the download failed [rutasSinLugares].
List<String> rutasBuscarVacioDe(SitiosEstado sitios) => switch (sitios) {
  SitiosEstado.listo => const [rutasBuscarVacioLugares],
  SitiosEstado.cargando => const [rutasBuscarVacio],
  SitiosEstado.sinDatos => const [rutasBuscarVacio, rutasSinLugares],
};

/// The message under a search that found nothing for [texto], saying when
/// the places file is not on the phone.
String rutasSinCoincidencia(String texto, SitiosEstado sitios) =>
    sitios == SitiosEstado.listo
    ? 'No encontramos “$texto”. Prueba con otro nombre, o con una estación, '
          'un paradero o un cruce cercano. Todavía no buscamos direcciones.'
    : 'No encontramos “$texto”. La lista de lugares aún no está en tu '
          'teléfono: conéctate a internet y vuelve a intentar, o busca una '
          'estación, un paradero o un cruce.';

/// The word for a sitio's `tipo`, as the row starts its detail; «Lugar» for
/// a `tipo` the app does not know.
String categoriaSitio(String tipo) => _categorias[tipo] ?? 'Lugar';

const _categorias = {
  'universidad': 'Universidad',
  'instituto': 'Instituto',
  'hospital': 'Hospital',
  'centro_medico': 'Centro médico',
  'centro_comercial': 'Centro comercial',
  'barrio': 'Barrio',
  'localidad': 'Localidad',
  'parque': 'Parque',
  'estadio': 'Estadio',
  'deporte': 'Escenario deportivo',
  'museo': 'Museo',
  'biblioteca': 'Biblioteca',
  'teatro': 'Teatro',
  'plaza_mercado': 'Plaza de mercado',
  'interes': 'Sitio de interés',
  'eventos': 'Eventos',
  'aeropuerto': 'Aeropuerto',
  'alcaldia': 'Alcaldía',
  'entidad': 'Entidad pública',
  'justicia': 'Justicia',
  'iglesia': 'Iglesia',
  'terminal': 'Terminal',
};

/// «Centro comercial · paradero Portal Norte, a 5 min a pie», or for a far
/// sitio «… · el paradero más cercano queda a 1,6 km», the dot and the
/// numbers held to their words.
String sitioDetalle(Sitio sitio, LugarEncontrado lugar) {
  final categoria = '${categoriaSitio(sitio.tipo)}\u00A0· ';
  if (lugar.lejos) {
    final distancia = distanceText(lugar.metros).replaceAll(' ', '\u00A0');
    return '${categoria}el paradero más cercano queda a $distancia';
  }
  final minutos = lugar.minutosAPie;
  final caminata = minutos == null ? '' : ', a\u00A0${caminataTexto(minutos)}';
  return '${categoria}paradero ${lugar.paradero.nombre}$caminata';
}

/// «Lugar. Teatro Libre, teatro. Paradero más cercano: Calle 72.», with
/// «, a 5 minutos a pie» or, far, «, a 1,6 kilómetros».
String sitioHablado(Sitio sitio, LugarEncontrado lugar) {
  final minutos = lugar.minutosAPie;
  final lejos = lugar.lejos
      ? ', a ${distanceSpoken(lugar.metros)}'
      : minutos == null
      ? ''
      : ', a ${minutesSpoken(minutos)} a pie';
  return 'Lugar. ${sitio.nombre}, ${categoriaSitio(sitio.tipo).toLowerCase()}. '
      'Paradero más cercano: ${lugar.paradero.nombre}$lejos.';
}

/// An end as it is read: the stop, or «{lugar}, paradero {stop}».
String extremoHablado(Paradero paradero, Sitio? sitio) => sitio == null
    ? paradero.nombre
    : '${sitio.nombre}, paradero ${paradero.nombre}';

/// «Paradero Portal Norte», under an end that is a sitio.
String paraderoDeSitio(Paradero paradero) => 'Paradero ${paradero.nombre}';

/// "1 resultado" or "3 resultados", announced when the list changes.
String rutasResultados(int n) => n == 1 ? '1 resultado' : '$n resultados';

/// "· 3 paraderos" after a place that stands on both sides of the road.
String paraderosGemelos(int n) => '$n paraderos';

/// The kind of stop as the screen reader says it.
String tipoHablado(ParaderoTipo tipo) =>
    tipo == ParaderoTipo.troncal ? 'Estación' : 'Paradero';

/// An address as it is read: "AC 100 - KR 54" is "AC 100 con KR 54".
String direccionHablada(String direccion) =>
    direccion.replaceAll(RegExp(r'\s+[-–]\s+'), ' con ');

/// "Paradero C.C. Iserra 100, AC 100 con KR 54, 3 paraderos", or for a
/// sitio [sitioHablado].
String lugarHablado(LugarEncontrado lugar) {
  if (lugar.sitio case final Sitio s) return sitioHablado(s, lugar);
  final p = lugar.paradero;
  return [
    '${tipoHablado(p.tipo)} ${p.nombre}',
    if (p.direccion case final String d) direccionHablada(d),
    if (lugar.cuantos > 1) paraderosGemelos(lugar.cuantos),
  ].join(', ');
}

String transbordosTexto(int n) => switch (n) {
  0 => 'Sin transbordos',
  1 => '1 transbordo',
  _ => '$n transbordos',
};

String transbordosHablado(int n) => switch (n) {
  0 => 'Sin transbordos',
  1 => 'Un transbordo',
  _ => '$n transbordos',
};

String paradasTexto(int n) => n == 1 ? '1 parada' : '$n paradas';

/// «Sal a las 4:05 p. m.» from where the person is, or «Sale a las» the bus.
String salidaTexto(OpcionVista v) =>
    '${v.salDesdeTi ? 'Sal' : 'Sale'} a las ${horaCorta(v.inicio)}';

/// «(en 6 min)» until the person must leave.
String enMinutos(OpcionVista v, DateTime ahora) =>
    '(en ${minutosHasta(v.inicio, ahora)} min)';

String llegasTexto(OpcionVista v) => 'Llegas a las ${horaCorta(v.llegada)}';

/// The service word after a route pill, or null when the feed gave none.
String? servicioTexto(TramoBus bus) => bus.servicio?.nombre;

/// "Opción 1, llega primero. 42 minutos. Sal a las …. Es un horario."
String opcionHablada(OpcionVista v, int numero) => [
  numero == 1 ? 'Opción 1, llega primero.' : 'Opción $numero.',
  '${minutesSpoken(v.totalMinutos)}.',
  '${salidaTexto(v)}.',
  '${llegasTexto(v)}.',
  '${transbordosHablado(v.opcion.transbordos)}.',
  if (v.caminata > 0) '${minutesSpoken(v.caminata)} a pie.',
  'Es un horario.',
].join(' ');

/// "Paso 2 de 5. 4:09 p. m. Toma el TransMilenio B13 hacia …".
String pasoHablado(PasoRuta paso, int numero, int total) {
  final hora = paso.hora == null ? '' : ' ${horaCorta(paso.hora!)}.';
  final texto = switch (paso.tipo) {
    PasoTipo.camina =>
      '${_camina(paso.minutos ?? 1)} ${minutesSpoken(paso.minutos ?? 1)} '
          'hasta ${paso.lugar}.',
    PasoTipo.sube => _tomaHablado(paso.bus!),
    PasoTipo.baja => 'Bájate en ${paso.lugar}.',
    PasoTipo.llega => 'Llegas a ${paso.lugar}.',
  };
  return 'Paso $numero de $total.$hora $texto';
}

String _tomaHablado(TramoBus bus) {
  final servicio = servicioTexto(bus) ?? 'bus';
  final minutos = minutosEntre(bus.horaSube, bus.horaBaja);
  final ruta = bus.ruta.isEmpty ? '' : ' ${bus.ruta}';
  final hacia = bus.hacia == null ? '' : ' hacia ${bus.hacia}';
  return 'Toma el $servicio$ruta$hacia en ${bus.sube.nombre}. '
      '${paradasTexto(bus.paradas)}, ${minutesSpoken(minutos)}.';
}

/// «Sube en Calle 72 · 6 paradas · 14 min», with non-breaking spaces so no
/// line starts with «·» and no number is split from its word.
String subeDetalle(TramoBus bus) {
  final minutos = minutosEntre(bus.horaSube, bus.horaBaja);
  final paradas = paradasTexto(bus.paradas).replaceAll(' ', '\u00A0');
  return 'Sube en ${bus.sube.nombre}\u00A0· $paradas\u00A0· $minutos\u00A0min';
}

/// «1 transbordo · 4 min a pie», the dot held to the word before it.
String lineaDetalle(OpcionVista v) => [
  transbordosTexto(v.opcion.transbordos),
  if (v.caminata > 0) caminataTexto(v.caminata),
].join('\u00A0· ');

/// «17 min a pie», held together so «pie» never sits alone on a line.
String caminataTexto(int minutos) => '$minutos\u00A0min\u00A0a\u00A0pie';

/// «Camina unos 4 min hasta Calle 72».
String caminaTexto(PasoRuta paso) =>
    '${_camina(paso.minutos ?? 1)} ${paso.minutos ?? 1} min hasta ${paso.lugar}';

String _camina(int minutos) => minutos == 1 ? 'Camina' : 'Camina unos';

/// The first option read step by step, for Escuchar.
String opcionLeida(OpcionVista v) => [
  rutasHorarios,
  opcionHablada(v, 1),
  for (var i = 0; i < v.pasos.length; i++)
    pasoHablado(v.pasos[i], i + 1, v.pasos.length),
].join(' ');
