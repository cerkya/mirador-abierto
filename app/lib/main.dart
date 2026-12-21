import 'dart:async';
import 'dart:io';

import 'package:core/core.dart';
import 'package:firebase_core/firebase_core.dart';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'mirador_app.dart';
import 'src/analitica/activa_ping.dart';
import 'src/analitica/crash_reporter.dart';
import 'src/analitica/mirador_posthog.dart';
import 'src/clinicas/clinicas_api.dart';
import 'src/compartir/card_sharer.dart';
import 'src/empresas/empresas_api.dart';
import 'src/empresas/revisar_feature.dart';
import 'src/hoy/dinero.dart';
import 'src/hoy/hoy_apis.dart';
import 'src/hoy/hoy_feature.dart';
import 'src/hoy/pico_y_placa_store.dart';
import 'src/hoy/stored_catalog.dart';
import 'src/hoy/wifi.dart';
import 'src/lugares/archivo_sitios.dart';
import 'src/lugares/sitio.dart';
import 'src/medicinas/local_avisador.dart';
import 'src/medicinas/medicina_catalog.dart';
import 'src/medicinas/medicina_catalog_api.dart';
import 'src/medicinas/recordatorios.dart';
import 'src/mercado/mercado_api.dart';
import 'src/mercado/mercado_feature.dart';
import 'src/mercado/precios_widget.dart';
import 'src/mercado/sipsa_api.dart';
import 'src/obras/obras_api.dart';
import 'src/obras/obras_seguidas.dart';
import 'src/paraderos/buses_api.dart';
import 'src/paraderos/ciclorrutas_api.dart';
import 'src/paraderos/ciclorrutas_archivo.dart';
import 'src/paraderos/ciclorrutas_layer.dart';
import 'src/paraderos/device_location.dart';
import 'src/paraderos/llegadas_api.dart';
import 'src/paraderos/novedades_api.dart';
import 'src/paraderos/paraderos_api.dart';
import 'src/paraderos/paraderos_catalog.dart';
import 'src/paraderos/paraderos_feature.dart';
import 'src/paraderos/salidas_api.dart';
import 'src/paraderos/ultima_parada.dart';
import 'src/quejas/mis_quejas.dart';
import 'src/quejas/quejas_borrador.dart';
import 'src/quejas/quejas_feature.dart';
import 'src/read_aloud/speaker.dart';
import 'src/rutas/recientes_store.dart';
import 'src/rutas/rutas_api.dart';
import 'src/settings/municipio.dart';
import 'src/settings/settings_cubit.dart';
import 'src/settings/settings_store.dart';
import 'src/shell/mirador_feature.dart';

/// The features of the app, one entry per tab.
List<MiradorFeature> buildFeatures({
  required MedicinaCatalog medicinas,
  required RecordatoriosStore recordatorios,
  required ParaderosCatalog paraderos,
  required MercadoApi mercado,
  required SipsaApi sipsa,
  required MunicipiosCatalog municipios,
  required ObrasSeguidasStore seguidas,
  required MisQuejasStore enviadas,
  required Catalog<WifiIndex> wifi,
  required PicoYPlacaStore picoYPlaca,
  required Catalog<Dinero> dinero,
  required QuejasBorradores borradores,
  required UltimaParadaStore ultimaParada,
  required RecientesRutasStore recientesRutas,
  required ArchivoSitios lugares,
  PreciosWidget preciosWidget = const SinPreciosWidget(),
}) {
  final avisador = LocalAvisador();
  return [
    HoyFeature(
      aire: HttpAireApi(),
      wifi: wifi,
      picoYPlaca: HttpPicoYPlacaApi(),
      location: const GeolocatorDeviceLocation(),
      store: picoYPlaca,
      dinero: dinero,
    ),
    RevisarFeature(
      empresas: HttpEmpresasApi(),
      medicinas: medicinas,
      obras: HttpObrasApi(),
      clinicas: HttpClinicasApi(),
      seguidas: seguidas,
      recordatorios: recordatorios,
      avisador: avisador,
    ),
    MercadoFeature(
      api: mercado,
      sipsa: sipsa,
      municipios: municipios,
      widget: preciosWidget,
    ),
    ParaderosFeature(
      catalog: paraderos,
      location: const GeolocatorDeviceLocation(),
      salidas: HttpSalidasApi(),
      llegadas: HttpLlegadasApi(),
      novedades: HttpNovedadesApi(),
      buses: HttpBusesApi(),
      ultima: ultimaParada,
      rutas: HttpRutasApi(),
      recientes: recientesRutas,
      sitios: lugares.sitios,
      sitiosEstado: lugares.estado,
      reintentarSitios: () => unawaited(lugares.cargar()),
    ),
    QuejasFeature(
      borradores: borradores,
      enviadas: enviadas,
      avisador: avisador,
    ),
  ];
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final preferences = await SharedPreferences.getInstance();
  final support = await getApplicationSupportDirectory();
  final settings = SettingsCubit(SettingsStore(preferences));
  await settings.load();
  final analytics = ConsentGatedAnalyticsService(
    const MiradorPosthog(),
    SharedPrefsService(preferences),
  );
  await analytics.init();
  await _reportCrashes(analytics);
  unawaited(const SystemCardSharer().purge());
  unawaited(ActivaPing(preferences).sendIfNeeded());
  final municipios = AssetMunicipiosCatalog(rootBundle);
  final lugares = ArchivoSitios(
    StoredCatalog<SitiosIndex>(
      name: 'lugares',
      fetch: HttpLugaresApi().fetch,
      directory: Directory('${support.path}/lugares'),
      preferences: preferences,
      parse: (bytes) => compute(parseSitios, bytes),
    ),
  );
  unawaited(lugares.cargar());
  lugares.seguirAlVolver();
  final ciclorrutas = ArchivoCiclorrutas(
    StoredCatalog<RedCiclorrutas>(
      name: 'ciclorrutas',
      fetch: HttpCiclorrutasApi().fetch,
      directory: Directory('${support.path}/ciclorrutas'),
      preferences: preferences,
      parse: (bytes) => compute(parseCiclorrutas, bytes),
    ),
  );
  runApp(
    CiclorrutasScope(
      archivo: ciclorrutas,
      child: MiradorApp(
        settings: settings,
        speaker: PhoneSpeaker(),
        analytics: analytics,
        municipios: municipios,
        features: buildFeatures(
          mercado: HttpMercadoApi(preferences: preferences),
          sipsa: HttpSipsaApi(preferences: preferences),
          municipios: municipios,
          preciosWidget: defaultTargetPlatform == TargetPlatform.android
              ? AndroidPreciosWidget(preferences)
              : const SinPreciosWidget(),
          seguidas: FileObrasSeguidasStore(
            directory: Directory('${support.path}/obras'),
          ),
          enviadas: FileMisQuejasStore(
            directory: Directory('${support.path}/quejas'),
          ),
          borradores: FileQuejasBorradores(
            directory: Directory('${support.path}/quejas'),
            preferences: preferences,
          ),
          medicinas: StoredMedicinaCatalog(
            api: HttpMedicinaCatalogApi(),
            directory: Directory('${support.path}/medicamentos'),
            preferences: preferences,
          ),
          recordatorios: FileRecordatoriosStore(
            directory: Directory('${support.path}/recordatorios'),
          ),
          wifi: StoredCatalog<WifiIndex>(
            name: 'wifi',
            fetch: HttpWifiApi().fetch,
            directory: Directory('${support.path}/wifi'),
            preferences: preferences,
            parse: parseWifi,
          ),
          picoYPlaca: PrefsPicoYPlacaStore(preferences),
          ultimaParada: PrefsUltimaParadaStore(preferences),
          recientesRutas: FileRecientesRutasStore(
            directory: Directory('${support.path}/rutas'),
          ),
          dinero: StoredCatalog<Dinero>(
            name: 'dinero',
            fetch: HttpDineroApi().fetch,
            directory: Directory('${support.path}/dinero'),
            preferences: preferences,
            parse: parseDinero,
          ),
          lugares: lugares,
          paraderos: StoredParaderosCatalog(
            api: HttpParaderosApi(),
            directory: Directory('${support.path}/paraderos'),
            preferences: preferences,
          ),
        ),
      ),
    ),
  );
}

Future<void> _reportCrashes(IAnalyticsConsent consent) async {
  try {
    await Firebase.initializeApp();
  } catch (e) {
    debugPrint('[firebase] not configured on this platform: $e');
    return;
  }
  final reporter = CrashReporter(
    consent,
    FirebaseCrashCollection(),
    releaseMode: kReleaseMode,
  );
  FlutterError.onError = reporter.recordFlutterError;
  PlatformDispatcher.instance.onError = reporter.recordUncaughtError;
  unawaited(reporter.followConsent());
}
