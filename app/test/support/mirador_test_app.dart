import 'dart:async';
import 'dart:io';

import 'package:core/core.dart';
import 'package:core_ui/core_ui.dart';
import 'package:mirador/mirador_app.dart';
import 'package:mirador/src/clinicas/clinicas_api.dart';
import 'package:mirador/src/compartir/card_sharer.dart';
import 'package:mirador/src/empresas/empresas_api.dart';
import 'package:mirador/src/empresas/revisar_feature.dart';
import 'package:mirador/src/empresas/revisar_screen.dart';
import 'package:mirador/src/hoy/dinero.dart';
import 'package:mirador/src/hoy/hoy_apis.dart';
import 'package:mirador/src/hoy/hoy_feature.dart';
import 'package:mirador/src/hoy/pico_y_placa_store.dart';
import 'package:mirador/src/hoy/stored_catalog.dart';
import 'package:mirador/src/hoy/wifi.dart';
import 'package:mirador/src/medicinas/medicina_catalog.dart';
import 'package:mirador/src/medicinas/recordatorios.dart';
import 'package:mirador/src/medicinas/registro_ocr.dart';
import 'package:mirador/src/mercado/mercado_api.dart';
import 'package:mirador/src/mercado/mercado_feature.dart';
import 'package:mirador/src/mercado/sipsa_api.dart';
import 'package:mirador/src/obras/obras_api.dart';
import 'package:mirador/src/obras/obras_seguidas.dart';
import 'package:mirador/src/paraderos/device_location.dart';
import 'package:mirador/src/paraderos/paraderos_catalog.dart';
import 'package:mirador/src/paraderos/paraderos_feature.dart';
import 'package:mirador/src/quejas/mis_quejas.dart';
import 'package:mirador/src/quejas/quejas_borrador.dart';
import 'package:mirador/src/quejas/quejas_feature.dart';
import 'package:mirador/src/read_aloud/speaker.dart';
import 'package:mirador/src/settings/municipio.dart';
import 'package:mirador/src/settings/settings.dart';
import 'package:mirador/src/settings/settings_cubit.dart';
import 'package:mirador/src/shell/mirador_feature.dart';

import '../analitica/fakes.dart' show MemoryPrefs, RecordingSdk;
import '../clinicas/fakes.dart';
import '../compartir/fakes.dart';
import '../empresas/fake_empresas_api.dart';
import '../hoy/dinero_fixtures.dart';
import '../hoy/fakes.dart';
import '../medicinas/fixtures.dart';
import '../mercado/fake_mercado_api.dart';
import '../obras/fakes.dart';
import '../paraderos/fakes.dart' show FakeDeviceLocation, FakeParaderosCatalog;
import '../quejas/mis_quejas_fakes.dart';

List<MiradorFeature> fakeFeatures({
  EmpresasApi? empresas,
  MedicinaCatalog? medicinas,
  RecordatoriosStore? recordatorios,
  Avisador? avisador,
  LectorDeCaja? lector,
  MercadoApi? mercado,
  SipsaApi? sipsa,
  ObrasApi? obras,
  ClinicasApi? clinicas,
  ObrasSeguidasStore? seguidas,
  ParaderosCatalog? paraderos,
  DeviceLocation? location,
  MisQuejasStore? enviadas,
  AireApi? aire,
  Catalog<WifiIndex>? wifi,
  PicoYPlacaApi? picoYPlaca,
  PicoYPlacaStore? picoYPlacaStore,
  Catalog<Dinero>? dinero,
  QuejasBorradores? borradores,
  DateTime Function() now = DateTime.now,
}) => [
  HoyFeature(
    aire: aire ?? FakeAireApi(),
    wifi: wifi ?? FakeWifiCatalog(index: wifiDeEjemplo()),
    picoYPlaca: picoYPlaca ?? FakePicoYPlacaApi(),
    location: location ?? FakeDeviceLocation(),
    store: picoYPlacaStore ?? MemoryPicoYPlacaStore(),
    dinero: dinero ?? FakeDineroCatalog(guardado: dineroDeEjemplo()),
    now: now,
  ),
  RevisarFeature(
    empresas: empresas ?? FakeEmpresasApi(),
    medicinas: medicinas ?? FakeMedicinaCatalog(),
    obras: obras ?? FakeObrasApi(),
    clinicas: clinicas ?? FakeClinicasApi(),
    seguidas: seguidas ?? MemoryObrasSeguidasStore(),
    recordatorios: recordatorios ?? MemoryRecordatoriosStore(),
    avisador: avisador ?? FakeAvisador(),
    lector: lector ?? FakeLectorDeCaja(),
  ),
  MercadoFeature(
    api: mercado ?? FakeMercadoApi(),
    sipsa: sipsa ?? FakeSipsaApi(),
    municipios: FileMunicipiosCatalog(),
    now: now,
  ),
  ParaderosFeature(
    catalog: paraderos ?? FakeParaderosCatalog(),
    location: location ?? FakeDeviceLocation(),
  ),
  QuejasFeature(
    now: now,
    borradores: borradores ?? MemoryQuejasBorradores(),
    enviadas: enviadas ?? MemoryMisQuejasStore(),
    avisador: avisador ?? FakeAvisador(),
  ),
];

MiradorApp miradorTestApp({
  required SettingsCubit settings,
  required Speaker speaker,
  List<MiradorFeature>? features,
  ConsentGatedAnalyticsService? analytics,
  UrlOpener? openUrl,
  CardSharer? cardSharer,
  String? initialRoute,
  Set<Movilidad>? movilidad = const {Movilidad.bus},
  DeviceLocation? location,
}) {
  if (movilidad != null && settings.state.movilidad == null) {
    unawaited(settings.setMovilidad(movilidad));
  }
  return _app(
    settings: settings,
    speaker: speaker,
    features: features,
    analytics: analytics,
    openUrl: openUrl,
    cardSharer: cardSharer,
    initialRoute: initialRoute,
    location: location,
  );
}

MiradorApp _app({
  required SettingsCubit settings,
  required Speaker speaker,
  List<MiradorFeature>? features,
  ConsentGatedAnalyticsService? analytics,
  UrlOpener? openUrl,
  CardSharer? cardSharer,
  String? initialRoute,
  DeviceLocation? location,
}) => MiradorApp(
  settings: settings,
  speaker: speaker,
  features: features ?? fakeFeatures(),
  analytics:
      analytics ?? ConsentGatedAnalyticsService(RecordingSdk(), MemoryPrefs()),
  openUrl: openUrl ?? ckLaunchUrl,
  cardSharer: cardSharer ?? RecordingCardSharer(),
  initialRoute: initialRoute ?? '/',
  location: location ?? FakeDeviceLocation(),
  municipios: FileMunicipiosCatalog(),
);

class FileMunicipiosCatalog implements MunicipiosCatalog {
  static final _municipios = Municipios.parse(
    File('assets/municipios.json').readAsStringSync(),
  );

  @override
  Future<Municipios> cargar() async => _municipios;
}
