import 'dart:convert';

import 'package:mirador/src/lugares/sitio.dart';
import 'package:mirador/src/paraderos/geo.dart';
import 'package:mirador/src/paraderos/paradero.dart';

import 'package:mirador/src/rutas/rutas_api.dart';
import 'package:mirador/src/rutas/rutas_models.dart';

import '../paraderos/fakes.dart';
import 'rutas_json.dart';

const personaCalle72 = GeoPoint(4.6580, -74.0600);

final rutasStopsJson = <Map<String, Object?>>[
  stopJson(
    'troncal-07009',
    'Calle 72',
    'troncal',
    4.6575,
    -74.0600,
    direccion: 'AK 14 - CL 72',
  ),
  stopJson(
    'troncal-07103',
    'Av. Chile',
    'troncal',
    4.666353,
    -74.074575,
    direccion: 'KR 30 - CL 72',
  ),
  stopJson(
    'troncal-02000',
    'Portal Norte',
    'troncal',
    4.754623,
    -74.046045,
    direccion: 'AK 45 - CL 174',
  ),
  stopJson(
    'troncal-09100',
    'Calle 127',
    'troncal',
    4.7029,
    -74.0496,
    direccion: 'AK 45 - CL 127',
  ),
  stopJson(
    'zonal-001C00',
    'C.C. Iserra 100',
    'zonal',
    4.6880,
    -74.0610,
    direccion: 'AC 100 - KR 54',
  ),
  stopJson(
    'zonal-001A00',
    'C.C. Iserra 100',
    'zonal',
    4.6878,
    -74.0612,
    direccion: 'AC 100 - KR 54',
  ),
  stopJson(
    'zonal-001B00',
    'C.C. Iserra 100',
    'zonal',
    4.6881,
    -74.0614,
    direccion: 'AC 100 - KR 54',
  ),
  stopJson(
    'zonal-200A00',
    'Pq. Alcázares',
    'zonal',
    4.6640,
    -74.0700,
    direccion: 'AC 72 - KR 27',
  ),
  stopJson(
    'zonal-201A00',
    'Pq. Alcázares',
    'zonal',
    4.6700,
    -74.0700,
    direccion: 'AK 24 - CL 68',
  ),
  stopJson(
    'zonal-300A00',
    'Calle 127A',
    'zonal',
    4.7040,
    -74.0500,
    direccion: 'CL 127A - KR 15',
  ),
  stopJson(
    'zonal-400A00',
    'Barrio 1127',
    'zonal',
    4.6000,
    -74.1000,
    direccion: 'KR 80 - CL 3',
  ),
  stopJson(
    'zonal-500A00',
    'Calle 72 - Carrera 11',
    'zonal',
    4.6560,
    -74.0590,
    direccion: 'CL 72 - KR 11',
  ),
  for (var i = 1; i <= 10; i++)
    stopJson(
      'zonal-6${i.toString().padLeft(2, '0')}A00',
      'Parada $i',
      'zonal',
      4.5 + i / 100,
      -74.2,
    ),
];

/// 400 m north of Portal Norte: a 5 min walk from it.
const santafe = Sitio(
  id: 'osm-w100',
  nombre: 'Centro Comercial Santafé',
  tipo: 'centro_comercial',
  punto: GeoPoint(4.75822, -74.046045),
);

/// A barrio at the point of [santafe]: never a walk.
const mazuren = Sitio(
  id: 'osm-n200',
  nombre: 'Mazurén',
  tipo: 'barrio',
  punto: GeoPoint(4.75822, -74.046045),
);

/// A park at the point of [santafe] whose radio covers the 400 m.
const fontanar = Sitio(
  id: 'osm-r300',
  nombre: 'Parque Fontanar',
  tipo: 'parque',
  punto: GeoPoint(4.75822, -74.046045),
  radio: 450,
);

/// 478 m north of Calle 72, its nearest stop: a 6 min walk.
const museoChico = Sitio(
  id: 'osm-n400',
  nombre: 'Museo del Chicó',
  tipo: 'museo',
  punto: GeoPoint(4.6618, -74.0600),
);

/// 111 m from Calle 72, its nearest stop.
const teatroLibre = Sitio(
  id: 'osm-n500',
  nombre: 'Teatro Libre',
  tipo: 'teatro',
  punto: GeoPoint(4.6585, -74.0600),
);

/// 72 m from Av. Chile, its nearest stop.
const parqueChile = Sitio(
  id: 'osm-n900',
  nombre: 'Parque de los Novios',
  tipo: 'parque',
  punto: GeoPoint(4.667, -74.0745),
);

const rutasSitios = SitiosIndex(
  sitios: [santafe, mazuren, fontanar, museoChico, teatroLibre, parqueChile],
);

Future<ParaderosIndex> rutasIndex() =>
    parseParaderos(stopsBody(stops: rutasStopsJson));

class FakeRutasApi implements RutasApi {
  FakeRutasApi([Future<RutasRespuesta> Function(String, String)? onPlan])
    : onPlan = onPlan ?? ((_, _) async => parseRutas(jsonEncode(rutasBody())));

  Future<RutasRespuesta> Function(String desde, String hasta) onPlan;
  final calls = <(String, String)>[];

  @override
  Future<RutasRespuesta> plan(String desde, String hasta) {
    calls.add((desde, hasta));
    return onPlan(desde, hasta);
  }
}
