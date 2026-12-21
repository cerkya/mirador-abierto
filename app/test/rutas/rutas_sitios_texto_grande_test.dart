import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mirador/src/lugares/sitio.dart';
import 'package:mirador/src/paraderos/device_location.dart';
import 'package:mirador/src/paraderos/geo.dart';
import 'package:mirador/src/paraderos/paradero.dart';
import 'package:mirador/src/paraderos/paraderos_feature.dart';
import 'package:mirador/src/rutas/recientes_store.dart';
import 'package:mirador/src/rutas/rutas_models.dart';
import 'package:mirador/src/settings/settings.dart';
import 'package:mirador/src/settings/settings_cubit.dart';
import 'package:mirador/src/settings/settings_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../paraderos/fakes.dart';
import '../paraderos/salidas_fakes.dart';
import '../shell/fakes.dart';
import '../support/mirador_test_app.dart';
import 'rutas_fakes.dart';
import 'rutas_json.dart';

const gradoM = 111195.08;
const nbsp = ' ';

const privacidad =
    'Lo que escribes se queda en tu teléfono. Solo enviamos el código de '
    'dos paraderos: si eliges un lugar, el del paradero más cercano.';
const vacioConLugares =
    'Escribe un lugar, una estación, un paradero o un cruce. Por ejemplo: '
    'Hospital San Ignacio, Portal Norte, o calle 72 con 11.';
const vacioSinLugares =
    'Escribe una estación, un paradero o un cruce. Por ejemplo: Portal '
    'Norte, o calle 72 con 11.';
const sinBajar =
    'Aún no pudimos bajar la lista de lugares. Con conexión, se baja sola.';
const atribucion =
    'Lugares: © colaboradores de OpenStreetMap, openstreetmap.org/copyright';
const marcador = 'Lugar, estación o paradero';

const nombreMinisterio =
    'Ministerio de Medio Ambiente y de Desarrollo Sostenible - Autoridad '
    'Nacional de Licencias Ambientales';
const nombreParadaLarga =
    'Br. Buenos Aires II Sector Br. Buenos Aires II Sector Br. Buenos Aires '
    'II Sector';

final ministerio = Sitio(
  id: 'osm-w24368584',
  nombre: nombreMinisterio,
  tipo: 'entidad',
  punto: const GeoPoint(4.72 + 400 / gradoM, -74.03),
);
const palabras = Sitio(
  id: 'osm-n2',
  nombre: 'UniMonserrate-Unión Electrofisiatría Superintendencia',
  tipo: 'universidad',
  punto: GeoPoint(4.7029 - 300 / gradoM, -74.0496),
);
const lejano = Sitio(
  id: 'osm-w700',
  nombre: 'Club Campestre Los Arrayanes del Norte',
  tipo: 'deporte',
  punto: GeoPoint(4.754623 + 1600 / gradoM, -74.046045),
);
const pensionados = Sitio(
  id: 'osm-n5132266735',
  nombre:
      'Asociación Nacional de Pensionados por el Sistema de Seguridad Social',
  tipo: 'entidad',
  punto: GeoPoint(4.6575 + 320 / gradoM, -74.06),
);
const juntoA72 = Sitio(
  id: 'osm-r10628047',
  nombre:
      'Centro Cultural Hacienda El Cedro, Museo Francisco de Paula Santander',
  tipo: 'museo',
  punto: GeoPoint(4.6575 - 90 / gradoM, -74.06),
);
const barrio = Sitio(
  id: 'osm-n3',
  nombre: 'Urbanización Bolivia Sector Occidental IV - V -VI',
  tipo: 'barrio',
  punto: GeoPoint(4.666353 + 500 / gradoM, -74.074575),
);
const granja = Sitio(
  id: 'osm-n810',
  nombre: 'Granja Villa Mía',
  tipo: 'granja',
  punto: GeoPoint(4.6665, -74.0746),
);

final sitios = SitiosIndex(
  sitios: [ministerio, palabras, lejano, pensionados, juntoA72, barrio, granja],
);

final misStops = [
  ...rutasStopsJson,
  stopJson(
    'zonal-319A13',
    nombreParadaLarga,
    'zonal',
    4.72,
    -74.03,
    direccion: 'TV 1B Este - CL 7A Sur',
  ),
  stopJson(
    'zonal-COTR00',
    'COTRANSPENSILVANIA Multifamiliares Interindustrial',
    'zonal',
    4.73,
    -74.03,
    direccion: 'AK 7 - CL 117',
  ),
];

class Harness {
  Harness({List<String> recientes = const [], this.estado = SitiosEstado.listo})
    : recientes = MemoryRecientesRutasStore(recientes);

  final MemoryRecientesRutasStore recientes;
  final SitiosEstado estado;
  final api = FakeRutasApi();
  final speaker = FakeSpeaker();

  Future<void> pump(
    WidgetTester tester, {
    Size size = const Size(360, 800),
    TextSize textSize = TextSize.normal,
    ThemeChoice theme = ThemeChoice.light,
  }) async {
    tester.view.physicalSize = size * 3;
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final settings = SettingsCubit(
      SettingsStore(await SharedPreferences.getInstance()),
    );
    await settings.load();
    await settings.setTextSize(textSize);
    await settings.setTheme(theme);
    final index = await parseParaderos(stopsBody(stops: misStops));
    final location = FakeDeviceLocation(
      position: personaCalle72,
      checked: LocationAccess.granted,
    );
    final catalog = FakeParaderosCatalog(index: index);
    final reloj = utc(21, 0);
    await tester.pumpWidget(
      miradorTestApp(
        settings: settings,
        speaker: speaker,
        movilidad: const {Movilidad.bus},
        location: location,
        features: [
          for (final f in fakeFeatures(
            paraderos: catalog,
            location: location,
            now: () => reloj,
          ))
            if (f is ParaderosFeature)
              ParaderosFeature(
                catalog: catalog,
                location: location,
                salidas: FakeSalidasApi((id) async => const []),
                ultima: MemoryUltimaParadaStore(),
                now: () => reloj,
                rutas: api,
                recientes: recientes,
                sitios: ValueNotifier(
                  estado == SitiosEstado.listo ? sitios : null,
                ),
                sitiosEstado: ValueNotifier(estado),
                tileProvider: FakeTileProvider(),
              )
            else
              f,
        ],
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder get pantalla => find.byKey(const ValueKey('screen-rutas'));

  ScrollPosition posicion(WidgetTester tester) => tester
      .state<ScrollableState>(
        find.descendant(of: pantalla, matching: find.byType(Scrollable)).first,
      )
      .position;

  Future<void> moverme(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey('tab-Moverme')));
    await tester.pumpAndSettle();
  }

  Future<void> mostrar(WidgetTester tester, Finder target) async {
    await Scrollable.ensureVisible(tester.element(target), alignment: 0.3);
    await tester.pumpAndSettle();
  }

  Future<void> abrirPlanificador(WidgetTester tester) async {
    final campo = find.byKey(const ValueKey('donde-vas-campo'));
    await mostrar(tester, campo);
    await tester.tap(campo);
    await tester.pumpAndSettle();
  }

  Future<void> ver(WidgetTester tester, Finder target) async {
    if (target.evaluate().isEmpty) {
      final p = posicion(tester);
      p.jumpTo(0);
      await tester.pump();
      for (var i = 0; i < 200 && target.evaluate().isEmpty; i++) {
        if (p.pixels >= p.maxScrollExtent) break;
        p.jumpTo(math.min(p.pixels + 200, p.maxScrollExtent));
        await tester.pump();
      }
    }
    expect(target, findsOneWidget);
    await Scrollable.ensureVisible(tester.element(target));
    await tester.pumpAndSettle();
  }

  void _leer(Set<String> vistos) {
    final parrafos = find.descendant(
      of: pantalla,
      matching: find.byType(RichText),
    );
    for (final e in parrafos.evaluate()) {
      final texto = (e.widget as RichText).text.toPlainText().replaceAll(
        nbsp,
        ' ',
      );
      vistos.add(texto);
    }
  }

  Future<Set<String>> barrer(WidgetTester tester, String donde) async {
    final vistos = <String>{};
    expect(tester.takeException(), isNull, reason: donde);
    final p = posicion(tester);
    p.jumpTo(0);
    await tester.pump();
    _leer(vistos);
    expect(tester.takeException(), isNull, reason: donde);
    for (var i = 0; i < 400; i++) {
      if (p.pixels >= p.maxScrollExtent) break;
      p.jumpTo(math.min(p.pixels + 300, p.maxScrollExtent));
      await tester.pump();
      _leer(vistos);
      expect(
        tester.takeException(),
        isNull,
        reason: '$donde, scrolled to ${p.pixels}',
      );
    }
    p.jumpTo(0);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: donde);
    return vistos;
  }

  Future<void> escribir(WidgetTester tester, String texto) async {
    await ver(tester, find.byType(TextField));
    await tester.enterText(find.byType(TextField), texto);
    await tester.pumpAndSettle();
  }

  Future<void> editar(WidgetTester tester, String campo) async {
    final fila = find.byKey(ValueKey('rutas-fila-$campo'));
    await ver(tester, fila);
    await tester.tapAt(tester.getTopLeft(fila) + const Offset(20, 20));
    await tester.pumpAndSettle();
  }

  Future<void> elegir(WidgetTester tester, String id) async {
    final row = find.byKey(ValueKey('rutas-lugar-$id'));
    await ver(tester, row);
    await tester.tapAt(tester.getTopLeft(row) + const Offset(24, 24));
    await tester.pumpAndSettle();
  }

  Future<String> extremo(WidgetTester tester, String campo) async {
    final fila = find.byKey(ValueKey('rutas-fila-$campo'));
    await ver(tester, fila);
    return plano(tester, fila);
  }
}

String plano(WidgetTester tester, Finder f) => [
  for (final e
      in find.descendant(of: f, matching: find.byType(RichText)).evaluate())
    (e.widget as RichText).text.toPlainText().replaceAll(nbsp, ' '),
].join(' | ');

void entero(WidgetTester tester, Finder f, String donde) {
  for (final e
      in find.descendant(of: f, matching: find.byType(RichText)).evaluate()) {
    final p = e.renderObject! as RenderParagraph;
    expect(p.maxLines, isNull, reason: donde);
    expect(p.didExceedMaxLines, isFalse, reason: donde);
  }
}

Future<void> recorrer(
  WidgetTester tester, {
  required TextSize textSize,
  required ThemeChoice theme,
  double? delTelefono,
}) async {
  const size = Size(360, 800);
  if (delTelefono != null) {
    tester.platformDispatcher.textScaleFactorTestValue = delTelefono;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  }
  final h = Harness(recientes: [ministerio.id, 'zonal-319A13', pensionados.id]);
  await h.pump(tester, textSize: textSize, theme: theme, size: size);
  expect(tester.takeException(), isNull, reason: 'Hoy');

  await h.moverme(tester);
  expect(tester.takeException(), isNull, reason: 'Moverme');
  final chip = find.byKey(ValueKey('reciente-${ministerio.id}'));
  await h.mostrar(tester, chip);
  expect(tester.takeException(), isNull, reason: 'Moverme chips');
  expect(
    find.descendant(of: chip, matching: find.text(nombreMinisterio)),
    findsOneWidget,
  );
  expect(tester.getSize(chip).width, lessThanOrEqualTo(size.width));
  for (final id in ['zonal-319A13', pensionados.id]) {
    final otro = find.byKey(ValueKey('reciente-$id'));
    await h.mostrar(tester, otro);
    expect(tester.takeException(), isNull, reason: 'chip $id');
    expect(tester.getSize(otro).width, lessThanOrEqualTo(size.width));
  }

  await h.abrirPlanificador(tester);
  var vistos = await h.barrer(tester, 'search, empty');
  expect(vistos, contains(privacidad));
  expect(vistos, contains(vacioConLugares));
  expect(vistos, contains(marcador));
  expect(vistos, contains(atribucion), reason: 'recents hold a sitio');
  expect(vistos, contains(nombreMinisterio), reason: 'the recent by name');

  final esperado = {
    'ministerio': (
      ministerio.id,
      'Entidad pública · paradero $nombreParadaLarga, a 5 min a pie',
    ),
    'unimonserrate': (
      palabras.id,
      'Universidad · paradero Calle 127, a 4 min a pie',
    ),
    'arrayanes': (
      lejano.id,
      'Escenario deportivo · el paradero más cercano queda a 1,6 km',
    ),
    'urbanizacion': (barrio.id, 'Barrio · paradero Av. Chile'),
    'granja': (granja.id, 'Lugar · paradero Av. Chile'),
    'hacienda': (juntoA72.id, 'Museo · paradero Calle 72'),
  };
  for (final e in esperado.entries) {
    await h.escribir(tester, e.key);
    vistos = await h.barrer(tester, 'row «${e.key}»');
    expect(vistos, contains(atribucion), reason: e.key);
    final fila = find.byKey(ValueKey('rutas-lugar-${e.value.$1}'));
    await h.ver(tester, fila);
    expect(plano(tester, fila), endsWith(e.value.$2), reason: e.key);
    entero(tester, fila, e.key);
    expect(
      tester.getSize(find.byKey(ValueKey('rutas-sitio-marca-${e.value.$1}'))),
      const Size(44, 36),
      reason: 'the tile keeps its size',
    );
    expect(
      tester.getSize(fila).height,
      greaterThanOrEqualTo(64),
      reason: 'row minimum',
    );
    expect(tester.getSize(fila).width, lessThanOrEqualTo(size.width));
  }
  await h.escribir(tester, 'buenos aires');
  vistos = await h.barrer(tester, 'a long stop row');
  expect(vistos, contains(nombreParadaLarga));
  expect(vistos, isNot(contains(atribucion)), reason: 'a list of stops only');
  await h.escribir(tester, 'cotranspensilvania');
  await h.barrer(tester, 'a stop with long words');
  await h.escribir(tester, 'xyzzy');
  vistos = await h.barrer(tester, 'no match');
  expect(
    vistos,
    contains(
      'No encontramos “xyzzy”. Prueba con otro nombre, o con una estación, '
      'un paradero o un cruce cercano. Todavía no buscamos direcciones.',
    ),
  );
  expect(vistos, isNot(contains(atribucion)));

  h.api.onPlan = (_, _) async => RutasRespuesta(
    opciones: [
      RutaOpcion(
        sale: utc(21, 20),
        llega: utc(21, 50),
        transbordos: 0,
        caminata: 0,
        tramos: [
          TramoBus(
            ruta: 'J23',
            servicio: Servicio.troncal,
            hacia: nombreParadaLarga,
            sube: ParadaRuta(
              id: 'troncal-07009',
              nombre: 'Calle 72',
              hora: utc(21, 20),
            ),
            baja: ParadaRuta(
              id: 'zonal-319A13',
              nombre: nombreParadaLarga,
              hora: utc(21, 50),
            ),
            paradas: 12,
          ),
        ],
      ),
    ],
  );
  await h.escribir(tester, 'ministerio');
  await h.elegir(tester, ministerio.id);
  vistos = await h.barrer(tester, 'results with the last walk');
  expect(h.api.calls.last, ('troncal-07009', 'zonal-319A13'));
  var todo = vistos.join(' | ');
  expect(todo, contains('Bájate en $nombreParadaLarga'));
  expect(todo, contains('Camina unos 5 min hasta $nombreMinisterio'));
  expect(todo, contains('Llegas a $nombreMinisterio'));
  expect(
    await h.extremo(tester, 'hasta'),
    endsWith('Hasta | $nombreMinisterio | Paradero $nombreParadaLarga'),
  );
  entero(tester, find.byKey(const ValueKey('rutas-fila-hasta')), 'hasta');

  await h.editar(tester, 'desde');
  await h.barrer(tester, 'search for «Desde»');
  await h.escribir(tester, 'pensionados');
  await h.elegir(tester, pensionados.id);
  vistos = await h.barrer(tester, 'both ends sitios');
  expect(h.api.calls.last, ('troncal-07009', 'zonal-319A13'));
  todo = vistos.join(' | ');
  expect(todo, contains('Camina unos 4 min hasta Calle 72'));
  expect(todo, contains('Camina unos 5 min hasta $nombreMinisterio'));
  expect(
    await h.extremo(tester, 'desde'),
    endsWith('Desde | ${pensionados.nombre} | Paradero Calle 72'),
  );
  final cambio = find.byKey(const ValueKey('rutas-intercambiar'));
  await h.ver(tester, cambio);
  await tester.tap(cambio);
  await tester.pumpAndSettle();
  await h.barrer(tester, 'swapped');
  expect(h.api.calls.last, ('zonal-319A13', 'troncal-07009'));
  expect(
    await h.extremo(tester, 'hasta'),
    endsWith('Hasta | ${pensionados.nombre} | Paradero Calle 72'),
  );
  expect(
    await h.extremo(tester, 'desde'),
    endsWith('Desde | $nombreMinisterio | Paradero $nombreParadaLarga'),
  );

  final antes = h.api.calls.length;
  await h.editar(tester, 'desde');
  await h.escribir(tester, 'hacienda');
  await h.elegir(tester, juntoA72.id);
  vistos = await h.barrer(tester, 'same stop, two sitios');
  expect(
    vistos,
    contains(
      'Estos dos lugares quedan junto al mismo paradero. Llegas caminando.',
    ),
  );

  await h.editar(tester, 'hasta');
  await h.escribir(tester, 'calle 72');
  await h.elegir(tester, 'troncal-07009');
  vistos = await h.barrer(tester, 'same stop, one sitio');
  expect(
    vistos,
    contains('Calle 72 queda junto a ${juntoA72.nombre}. Llegas caminando.'),
  );
  expect(h.api.calls, hasLength(antes));

  for (final (motivo, texto) in [
    (
      'sin_ruta',
      'No encontramos una ruta en bus para este viaje. Prueba con una '
          'estación o un paradero cercano.',
    ),
    ('a_pie', '$nombreMinisterio está cerca. Llegas más rápido caminando.'),
    (
      'fuera_de_cobertura',
      'Todavía no tenemos rutas cerca de $nombreMinisterio. Prueba con una '
          'estación o un paradero cercano.',
    ),
  ]) {
    h.api.onPlan = (_, _) async => parseRutas(jsonEncode(sinOpciones(motivo)));
    await h.editar(tester, 'hasta');
    await h.escribir(tester, 'ministerio');
    await h.elegir(tester, ministerio.id);
    vistos = await h.barrer(tester, motivo);
    expect(vistos, contains(texto), reason: motivo);
    expect(
      vistos.contains('Cambiar destino'),
      motivo != 'a_pie',
      reason: motivo,
    );
  }
}

void main() {
  for (final theme in [ThemeChoice.light, ThemeChoice.dark]) {
    testWidgets('«Máxima» at 360 dp, ${theme.name}', (tester) async {
      await recorrer(tester, textSize: TextSize.max, theme: theme);
    });

    testWidgets('the phone\'s own scale 2.0 at 360 dp, ${theme.name}', (
      tester,
    ) async {
      await recorrer(
        tester,
        textSize: TextSize.normal,
        theme: theme,
        delTelefono: 2,
      );
    });

    testWidgets('normal text at 360 dp, ${theme.name}', (tester) async {
      await recorrer(tester, textSize: TextSize.normal, theme: theme);
    });
  }

  testWidgets('the phone\'s own scale 1.3 at 360 dp, light', (tester) async {
    await recorrer(
      tester,
      textSize: TextSize.normal,
      theme: ThemeChoice.light,
      delTelefono: 1.3,
    );
  });

  testWidgets('the download failed: the copy at «Máxima»', (tester) async {
    final h = Harness(estado: SitiosEstado.sinDatos);
    await h.pump(tester, textSize: TextSize.max);
    await h.moverme(tester);
    await h.abrirPlanificador(tester);
    var vistos = await h.barrer(tester, 'empty, no places');
    expect(vistos, contains(vacioSinLugares));
    expect(vistos, contains(sinBajar));
    expect(vistos, isNot(contains(vacioConLugares)));
    await h.escribir(tester, 'ministerio');
    vistos = await h.barrer(tester, 'no match, no places');
    expect(
      vistos,
      contains(
        'No encontramos “ministerio”. La lista de lugares aún no está en tu '
        'teléfono: conéctate a internet y vuelve a intentar, o busca una '
        'estación, un paradero o un cruce.',
      ),
    );
    expect(vistos.where((t) => t.contains('ni lugares')), isEmpty);
  });

  testWidgets('the first download is running: the stops copy only', (
    tester,
  ) async {
    final h = Harness(estado: SitiosEstado.cargando);
    await h.pump(tester);
    await h.moverme(tester);
    await h.abrirPlanificador(tester);
    final vistos = await h.barrer(tester, 'empty, downloading');
    expect(vistos, contains(vacioSinLugares));
    expect(vistos, isNot(contains(sinBajar)));
    expect(vistos, isNot(contains(vacioConLugares)));
    expect(vistos, isNot(contains(atribucion)));
  });

  testWidgets('TalkBack reads a sitio row and an end as the document says', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final h = Harness();
    await h.pump(tester);
    await h.moverme(tester);
    await h.abrirPlanificador(tester);
    for (final (texto, id, leido) in [
      (
        'ministerio',
        ministerio.id,
        'Lugar. $nombreMinisterio, entidad pública. Paradero más cercano: '
            '$nombreParadaLarga, a 5 minutos a pie.',
      ),
      (
        'arrayanes',
        lejano.id,
        'Lugar. Club Campestre Los Arrayanes del Norte, escenario deportivo. '
            'Paradero más cercano: Portal Norte, a 1,6 kilómetros.',
      ),
      (
        'hacienda',
        juntoA72.id,
        'Lugar. ${juntoA72.nombre}, museo. Paradero más cercano: Calle 72.',
      ),
    ]) {
      await h.escribir(tester, texto);
      final fila = find.byKey(ValueKey('rutas-lugar-$id'));
      await h.ver(tester, fila);
      expect(tester.getSemantics(fila).label, leido);
    }
    await h.escribir(tester, 'ministerio');
    await h.elegir(tester, ministerio.id);
    final fila = find.byKey(const ValueKey('rutas-fila-hasta'));
    await h.ver(tester, fila);
    expect(
      tester.getSemantics(fila).label,
      'Hasta, $nombreMinisterio, paradero $nombreParadaLarga',
    );
    semantics.dispose();
  });
}
