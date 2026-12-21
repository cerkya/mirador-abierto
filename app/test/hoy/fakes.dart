import 'dart:async';

import 'package:mirador/src/hoy/aire.dart';
import 'package:mirador/src/hoy/hoy_apis.dart';
import 'package:mirador/src/hoy/pico_y_placa.dart';
import 'package:mirador/src/hoy/pico_y_placa_store.dart';
import 'package:mirador/src/hoy/stored_catalog.dart';
import 'package:mirador/src/hoy/wifi.dart';
import 'package:mirador/src/paraderos/geo.dart';

import 'hoy_fixtures.dart';

AireEstacion estacion(
  String id,
  String nombre,
  double lat,
  double lon, {
  AireCategoria categoria = AireCategoria.daninaGruposSensibles,
  double pm25 = 38.3,
  DateTime? hora,
}) => AireEstacion(
  id: id,
  nombre: nombre,
  punto: GeoPoint(lat, lon),
  pm25: pm25,
  hora: hora ?? DateTime.utc(2026, 12, 1, 0),
  categoria: categoria,
);

final estacionesDeEjemplo = [
  estacion('rmcab-9', 'Kennedy', 4.62505, -74.161333),
  estacion(
    'rmcab-3',
    'Las Ferias',
    4.690,
    -74.082,
    categoria: AireCategoria.buena,
  ),
];

const cercaDeLasFerias = GeoPoint(4.6905, -74.0825);

const wifiParque = WifiPunto(
  id: '41',
  nombre: 'Parque de los Novios',
  punto: GeoPoint(4.6665, -74.0750),
  direccion: 'Calle 63 # 45-10',
);

const wifiLejos = WifiPunto(
  id: '99',
  nombre: 'Plaza lejana',
  punto: GeoPoint(4.80, -74.0),
);

class FakeAireApi implements AireApi {
  FakeAireApi({this.onEstaciones});

  Future<List<AireEstacion>> Function()? onEstaciones;
  int calls = 0;

  @override
  Future<List<AireEstacion>> estaciones() async {
    calls++;
    return onEstaciones == null ? estacionesDeEjemplo : await onEstaciones!();
  }
}

class FakeWifiCatalog implements Catalog<WifiIndex> {
  FakeWifiCatalog({this.index, this.onRefresh});

  WifiIndex? index;
  Future<({CatalogRefresh status, WifiIndex? value})> Function()? onRefresh;
  int refreshes = 0;

  @override
  Future<WifiIndex?> stored() async => index;

  @override
  Future<({CatalogRefresh status, WifiIndex? value})> refresh() async {
    refreshes++;
    return onRefresh == null
        ? (status: CatalogRefresh.skipped, value: null)
        : await onRefresh!();
  }
}

class FakePicoYPlacaApi implements PicoYPlacaApi {
  FakePicoYPlacaApi({this.onReglas, this.onMunicipio});

  Future<ReglasDescargadas> Function()? onReglas;
  Future<ReglasDescargadas> Function(String municipio)? onMunicipio;
  int calls = 0;
  final pedidos = <String?>[];

  @override
  Future<ReglasDescargadas> reglas({String? municipio}) async {
    calls++;
    pedidos.add(municipio);
    if (municipio != null) {
      if (onMunicipio != null) return onMunicipio!(municipio);
      final json = ciudadJson(municipio: municipio);
      return (reglas: parseReglas(json), texto: jsonText(json));
    }
    if (onReglas != null) return onReglas!();
    final json = reglasJson();
    return (reglas: parseReglas(json), texto: jsonText(json));
  }
}

class MemoryPicoYPlacaStore implements PicoYPlacaStore {
  MemoryPicoYPlacaStore({
    this.reglas,
    this.vehiculo,
    this.digito,
    this.primerDigito,
    Map<String, String>? otras,
  }) : otras = otras ?? {};

  @override
  String? reglas;
  @override
  Vehiculo? vehiculo;
  @override
  int? digito;
  @override
  int? primerDigito;
  final Map<String, String> otras;

  @override
  String? reglasDe(String municipio) => otras[municipio];

  @override
  Future<void> saveReglasDe(String municipio, String texto) async =>
      otras[municipio] = texto;

  @override
  Future<void> savePrimerDigito(int? digito) async => primerDigito = digito;

  @override
  Future<void> saveReglas(String texto) async => reglas = texto;

  @override
  Future<void> saveVehiculo(Vehiculo vehiculo) async =>
      this.vehiculo = vehiculo;

  @override
  Future<void> saveDigito(int? digito) async => this.digito = digito;
}

WifiIndex wifiDeEjemplo() => const WifiIndex(
  puntos: [
    wifiParque,
    wifiLejos,
    WifiPunto(
      id: '42',
      nombre: 'Biblioteca',
      punto: GeoPoint(4.6670, -74.0755),
    ),
    WifiPunto(id: '43', nombre: 'Colegio', punto: GeoPoint(4.6680, -74.0760)),
    WifiPunto(
      id: '44',
      nombre: 'Salón comunal',
      punto: GeoPoint(4.6690, -74.0765),
    ),
  ],
);

Completer<T> completer<T>() => Completer<T>();
