import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/painting.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:mirador/src/paraderos/device_location.dart';
import 'package:mirador/src/paraderos/geo.dart';
import 'package:mirador/src/paraderos/paradero.dart';
import 'package:mirador/src/paraderos/paraderos_api.dart';
import 'package:mirador/src/paraderos/paraderos_catalog.dart';
import 'package:mirador/src/paraderos/ultima_parada.dart';

Map<String, Object?> stopJson(
  String id,
  String nombre,
  String tipo,
  double lat,
  double lon, {
  String? direccion,
}) => {
  'id': id,
  'nombre': nombre,
  'tipo': tipo,
  'lat': lat,
  'lon': lon,
  'direccion': ?direccion,
};

final stopsJson = <Map<String, Object?>>[
  stopJson(
    'troncal-02000',
    'Portal Norte – Unicervantes',
    'troncal',
    4.754623,
    -74.046045,
    direccion: 'CL 173',
  ),
  stopJson(
    'troncal-07103',
    'AV. Chile',
    'troncal',
    4.666353,
    -74.074575,
    direccion: 'KR 30 - CL 72',
  ),
  stopJson(
    'troncal-04000',
    'Portal 80',
    'troncal',
    4.709829,
    -74.110506,
    direccion: 'KR 96',
  ),
  stopJson(
    'zonal-005A13',
    'Instituto Nacional de Cancerología',
    'zonal',
    4.588804,
    -74.084053,
    direccion: 'AC 1 - KR 9',
  ),
  stopJson('zonal-012A00', 'Br. San Bernardo', 'zonal', 4.590847, -74.0872),
  stopJson(
    'zonal-300A01',
    'Autopista Norte – Calle 174',
    'zonal',
    4.756,
    -74.0455,
    direccion: 'AK 45 - CL 174',
  ),
  stopJson(
    'zonal-100A01',
    'Cra. 30 – Calle 72',
    'zonal',
    4.66611,
    -74.07490,
    direccion: 'KR 30 - CL 72',
  ),
];

Uint8List stopsBody({
  List<Map<String, Object?>>? stops,
  String generado = '2026-11-29T07:00:00.000Z',
}) => Uint8List.fromList(
  utf8.encode(
    jsonEncode({'generado': generado, 'paraderos': stops ?? stopsJson}),
  ),
);

const avChile = GeoPoint(4.666353, -74.074575);

Future<ParaderosIndex> sampleIndex() => parseParaderos(stopsBody());

class FakeDeviceLocation implements DeviceLocation {
  FakeDeviceLocation({
    this.access = LocationAccess.granted,
    this.position = avChile,
    this.checked = LocationAccess.denied,
  });

  LocationAccess access;

  /// What [check] answers: the permission given before the app asks.
  LocationAccess checked;
  int checks = 0;
  GeoPoint? position;
  Completer<void>? holdRequest;
  Completer<void>? holdCurrent;
  int requests = 0;
  int reads = 0;
  int settingsOpened = 0;

  @override
  Future<LocationAccess> request() async {
    requests++;
    await holdRequest?.future;
    return access;
  }

  @override
  Future<LocationAccess> check() async {
    checks++;
    return checked;
  }

  @override
  Future<GeoPoint?> current() async {
    reads++;
    await holdCurrent?.future;
    return position;
  }

  @override
  Future<void> openSettings() async => settingsOpened++;
}

class FakeParaderosCatalog implements ParaderosCatalog {
  FakeParaderosCatalog({this.index, this.onRefresh});

  ParaderosIndex? index;
  Future<ParaderosRefresh> Function()? onRefresh;
  int refreshes = 0;
  int reads = 0;

  @override
  Future<ParaderosIndex?> stored() async {
    reads++;
    return index;
  }

  @override
  Future<ParaderosRefresh> refresh() async {
    refreshes++;
    return onRefresh == null ? const ParaderosSkipped() : await onRefresh!();
  }
}

class MemoryUltimaParadaStore implements UltimaParadaStore {
  MemoryUltimaParadaStore([this.codigo]);

  @override
  String? codigo;
  final guardados = <String>[];

  @override
  Future<void> guardar(String codigo) async {
    this.codigo = codigo;
    guardados.add(codigo);
  }
}

class FakeParaderosApi implements ParaderosApi {
  FakeParaderosApi([this.onFetch]);

  Future<ParaderosResponse> Function(String? etag)? onFetch;
  final etags = <String?>[];

  @override
  Future<ParaderosResponse> fetch({String? etag}) {
    etags.add(etag);
    return onFetch!(etag);
  }
}

const _whiteTilePng =
    'iVBORw0KGgoAAAANSUhEUgAAAQAAAAEAAQMAAABmvDolAAAAAXNSR0IB2cksfwAAAAlwSFlz'
    'AAALEwAACxMBAJqcGAAAAANQTFRF////p8QbyAAAAB9JREFUeJztwQENAAAAwqD3T20ON6AA'
    'AAAAAAAAAL4NIQAAAfFnIe4AAAAASUVORK5CYII=';

class FakeTileProvider extends TileProvider {
  @override
  ImageProvider<Object> getImage(
    TileCoordinates coordinates,
    TileLayer options,
  ) => MemoryImage(base64Decode(_whiteTilePng));
}
