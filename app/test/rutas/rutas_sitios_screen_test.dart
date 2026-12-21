import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mirador/src/lugares/sitio.dart';
import 'package:mirador/src/paraderos/geo.dart';
import 'package:mirador/src/rutas/rutas_copy.dart';
import 'package:mirador/src/settings/settings.dart';
import 'package:mirador/src/ui/mirador_tokens.dart';

import 'rutas_fakes.dart';
import 'rutas_harness.dart';
import 'rutas_screen_test.dart' show nbsp, rutas, sinPuntoAlInicio;

const lejano = Sitio(
  id: 'osm-w700',
  nombre: 'Club Campestre Los Arrayanes del Norte',
  tipo: 'deporte',
  punto: GeoPoint(4.769012, -74.046045),
);

const largo = Sitio(
  id: 'osm-r800',
  nombre:
      'Hospital Universitario Fundación Santa Fe de Bogotá, sede de '
      'consulta externa y urgencias del norte',
  tipo: 'hospital',
  punto: GeoPoint(4.7584, -74.0461),
);

const granja = Sitio(
  id: 'osm-n810',
  nombre: 'Granja Villa Mía',
  tipo: 'granja',
  punto: GeoPoint(4.6665, -74.0746),
);

final sitiosPantalla = SitiosIndex(
  sitios: [...rutasSitios.sitios, lejano, largo, granja],
);

const atribucion =
    'Lugares: © colaboradores de OpenStreetMap, '
    'openstreetmap.org/copyright';

const vacioConLugares =
    'Escribe un lugar, una estación, un paradero o un cruce. Por ejemplo: '
    'Hospital San Ignacio, Portal Norte, o calle 72 con 11.';

const vacioSinLugares =
    'Escribe una estación, un paradero o un cruce. Por ejemplo: '
    'Portal Norte, o calle 72 con 11.';

const sinBajar =
    'Aún no pudimos bajar la lista de lugares. Con conexión, se baja sola.';

const privacidad =
    'Lo que escribes se queda en tu teléfono. Solo enviamos el código de '
    'dos paraderos: si eliges un lugar, el del paradero más cercano.';

Finder fila(String id) => find.byKey(ValueKey('rutas-lugar-$id'));

Finder en(Finder padre, String texto) =>
    find.descendant(of: padre, matching: find.text(texto));

Future<RutasHarness> abierto(
  WidgetTester tester, {
  SitiosIndex? sitios,
  SitiosEstado estado = SitiosEstado.cargando,
  List<String> recientes = const [],
  TextSize textSize = TextSize.normal,
  ThemeChoice theme = ThemeChoice.light,
}) async {
  final h = RutasHarness(sitios: sitios, estado: estado, recientes: recientes);
  await h.pump(tester, textSize: textSize, theme: theme);
  await h.abrirPlanner(tester);
  return h;
}

void main() {
  group('sitio rows', () {
    testWidgets('with a walk: category, stop and minutes', (tester) async {
      final h = await abierto(tester, sitios: sitiosPantalla);
      await h.escribir(tester, 'santafe');
      final row = fila(santafe.id);
      expect(en(row, 'Centro Comercial Santafé'), findsOne);
      expect(
        en(
          row,
          'Centro comercial$nbsp· paradero Portal Norte, '
          'a${nbsp}5${nbsp}min${nbsp}a${nbsp}pie',
        ),
        findsOne,
      );
      sinPuntoAlInicio(tester);
    });

    testWidgets('without a walk: category and stop only', (tester) async {
      final h = await abierto(tester, sitios: sitiosPantalla);
      await h.escribir(tester, 'teatro libre');
      expect(
        en(fila(teatroLibre.id), 'Teatro$nbsp· paradero Calle 72'),
        findsOne,
      );
    });

    testWidgets('far: the distance to the nearest stop', (tester) async {
      final h = await abierto(tester, sitios: sitiosPantalla);
      await h.escribir(tester, 'arrayanes');
      final row = fila(lejano.id);
      expect(en(row, 'Club Campestre Los Arrayanes del Norte'), findsOne);
      expect(
        en(
          row,
          'Escenario deportivo$nbsp· el paradero más cercano queda a '
          '1,6${nbsp}km',
        ),
        findsOne,
      );
    });

    testWidgets('an unknown tipo reads «Lugar»', (tester) async {
      final h = await abierto(tester, sitios: sitiosPantalla);
      await h.escribir(tester, 'granja');
      expect(en(fila(granja.id), 'Lugar$nbsp· paradero Av. Chile'), findsOne);
    });

    test('every tipo of 1A has its label', () {
      expect(
        {
          for (final t in [
            'universidad',
            'instituto',
            'hospital',
            'centro_medico',
            'centro_comercial',
            'barrio',
            'localidad',
            'parque',
            'estadio',
            'deporte',
            'museo',
            'biblioteca',
            'teatro',
            'plaza_mercado',
            'interes',
            'eventos',
            'aeropuerto',
            'alcaldia',
            'entidad',
            'justicia',
            'iglesia',
            'terminal',
            '',
            'otra_cosa',
          ])
            t: categoriaSitio(t),
        },
        {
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
          '': 'Lugar',
          'otra_cosa': 'Lugar',
        },
      );
    });

    testWidgets('the mark is a 44×36 soft tile with the location icon', (
      tester,
    ) async {
      final h = await abierto(tester, sitios: sitiosPantalla);
      await h.escribir(tester, 'santafe');
      final tile = find.byKey(const ValueKey('rutas-sitio-marca-osm-w100'));
      expect(tester.getSize(tile), const Size(44, 36));
      final icon = tester.widget<Icon>(
        find.descendant(of: tile, matching: find.byType(Icon)),
      );
      final context = tester.element(tile);
      expect(icon.icon, CkIcons.location);
      expect(icon.color, context.ck.textPrimary);
      final box =
          tester
                  .widget<Container>(
                    find
                        .descendant(of: tile, matching: find.byType(Container))
                        .first,
                  )
                  .decoration!
              as BoxDecoration;
      expect(box.color, context.mirador.soft);
    });

    testWidgets('a stop row keeps its pill and detail', (tester) async {
      final h = await abierto(tester, sitios: sitiosPantalla);
      await h.escribir(tester, 'portal norte');
      final row = fila('troncal-02000');
      expect(en(row, 'TM'), findsOne);
      expect(en(row, 'AK${nbsp}45 - CL${nbsp}174'), findsOne);
    });
  });

  group('end captions', () {
    testWidgets('«Hasta» a sitio shows its name and «Paradero …» under it', (
      tester,
    ) async {
      final h = await abierto(tester, sitios: sitiosPantalla);
      await h.escribir(tester, 'santafe');
      await h.elegir(tester, santafe.id);
      final hasta = find.byKey(const ValueKey('rutas-fila-hasta'));
      expect(en(hasta, 'Centro Comercial Santafé'), findsOne);
      expect(en(hasta, 'Paradero Portal Norte'), findsOne);
      final caption = tester.widget<Text>(en(hasta, 'Paradero Portal Norte'));
      expect(caption.style?.fontSize, 14);
      expect(caption.style?.color, tester.element(hasta).ck.textSecondary);
    });

    testWidgets('«Desde» a sitio shows its name and its stop', (tester) async {
      final h = await abierto(tester, sitios: sitiosPantalla);
      await h.escribir(tester, 'portal norte');
      await h.elegir(tester, 'troncal-02000');
      await tester.tap(find.byKey(const ValueKey('rutas-fila-desde')));
      await tester.pumpAndSettle();
      await h.escribir(tester, 'museo chico');
      await h.elegir(tester, museoChico.id);
      final desde = find.byKey(const ValueKey('rutas-fila-desde'));
      expect(en(desde, 'Museo del Chicó'), findsOne);
      expect(en(desde, 'Paradero Calle 72'), findsOne);
      expect(en(desde, 'El paradero más cercano a ti'), findsNothing);
    });

    testWidgets('⇅ carries the sitio and its caption along', (tester) async {
      final h = await abierto(tester, sitios: sitiosPantalla);
      await h.escribir(tester, 'santafe');
      await h.elegir(tester, santafe.id);
      await tester.tap(find.byKey(const ValueKey('rutas-intercambiar')));
      await tester.pumpAndSettle();
      final desde = find.byKey(const ValueKey('rutas-fila-desde'));
      expect(en(desde, 'Centro Comercial Santafé'), findsOne);
      expect(en(desde, 'Paradero Portal Norte'), findsOne);
      expect(
        en(find.byKey(const ValueKey('rutas-fila-hasta')), 'Calle 72'),
        findsOne,
      );
    });
  });

  group('states', () {
    testWidgets('the field placeholder', (tester) async {
      final h = RutasHarness(sitios: sitiosPantalla);
      await h.pump(tester);
      await h.moverme(tester);
      expect(find.text('Lugar, estación o paradero'), findsOneWidget);
      expect(find.text('Estación, paradero o cruce'), findsNothing);
      await h.abrirPlanner(tester);
      expect(
        en(
          find.byKey(const ValueKey('rutas-campo-hasta')),
          'Lugar, estación o paradero',
        ),
        findsOne,
      );
    });

    testWidgets('search, empty, places on the phone', (tester) async {
      await abierto(tester, sitios: sitiosPantalla);
      expect(find.text(privacidad), findsOneWidget);
      expect(find.text(vacioConLugares), findsOneWidget);
      expect(find.text(vacioSinLugares), findsNothing);
      expect(find.text(sinBajar), findsNothing);
    });

    testWidgets('search, empty, places downloading the first time', (
      tester,
    ) async {
      await abierto(tester);
      expect(find.text(privacidad), findsOneWidget);
      expect(find.text(vacioSinLugares), findsOneWidget);
      expect(find.text(vacioConLugares), findsNothing);
      expect(find.text(sinBajar), findsNothing);
    });

    testWidgets('search, empty, places never downloaded and it failed', (
      tester,
    ) async {
      await abierto(tester, estado: SitiosEstado.sinDatos);
      expect(find.text(vacioSinLugares), findsOneWidget);
      expect(find.text(sinBajar), findsOneWidget);
      expect(find.text(vacioConLugares), findsNothing);
    });

    testWidgets('a stale copy whose refresh failed says nothing', (
      tester,
    ) async {
      await abierto(
        tester,
        sitios: sitiosPantalla,
        estado: SitiosEstado.sinDatos,
      );
      expect(find.text(vacioConLugares), findsOneWidget);
      expect(find.text(sinBajar), findsNothing);
    });

    testWidgets('the file arriving switches the copy and the list', (
      tester,
    ) async {
      final h = await abierto(tester, estado: SitiosEstado.sinDatos);
      await h.escribir(tester, 'santafe');
      expect(fila(santafe.id), findsNothing);
      h.sitios.value = sitiosPantalla;
      await tester.pumpAndSettle();
      expect(fila(santafe.id), findsOne);
    });

    testWidgets('search, no match, places on the phone', (tester) async {
      final h = await abierto(tester, sitios: sitiosPantalla);
      await h.escribir(tester, 'xyzzy');
      expect(
        find.text(
          'No encontramos “xyzzy”. Prueba con otro nombre, o con una '
          'estación, un paradero o un cruce cercano. Todavía no buscamos '
          'direcciones.',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('ni lugares'), findsNothing);
      expect(find.text(atribucion), findsNothing);
    });

    for (final estado in [SitiosEstado.cargando, SitiosEstado.sinDatos]) {
      testWidgets(
        'search, no match, places not on the phone (${estado.name})',
        (tester) async {
          final h = await abierto(tester, estado: estado);
          await h.escribir(tester, 'unicentro');
          expect(
            find.text(
              'No encontramos “unicentro”. La lista de lugares aún no está en '
              'tu teléfono: conéctate a internet y vuelve a intentar, o busca '
              'una estación, un paradero o un cruce.',
            ),
            findsOneWidget,
          );
          expect(find.textContaining('ni lugares'), findsNothing);
        },
      );
    }
  });

  group('attribution', () {
    testWidgets('under a list with a sitio row', (tester) async {
      final h = await abierto(tester, sitios: sitiosPantalla);
      await h.escribir(tester, 'santafe');
      expect(find.text(atribucion), findsOneWidget);
      final card = tester.getBottomLeft(fila(santafe.id));
      expect(tester.getTopLeft(find.text(atribucion)).dy, greaterThan(card.dy));
    });

    testWidgets('not under a list of stops only', (tester) async {
      final h = await abierto(tester, sitios: sitiosPantalla);
      await h.escribir(tester, 'portal norte');
      expect(fila('troncal-02000'), findsOne);
      expect(find.text(atribucion), findsNothing);
    });

    testWidgets('under recents that hold a sitio, not under stops only', (
      tester,
    ) async {
      await abierto(
        tester,
        sitios: sitiosPantalla,
        recientes: [santafe.id, 'troncal-02000'],
      );
      expect(fila(santafe.id), findsOne);
      expect(find.text(atribucion), findsOneWidget);
    });

    testWidgets('recents of stops only carry none', (tester) async {
      await abierto(
        tester,
        sitios: sitiosPantalla,
        recientes: ['troncal-02000'],
      );
      expect(fila('troncal-02000'), findsOne);
      expect(find.text(atribucion), findsNothing);
    });

    testWidgets('it is plain text', (tester) async {
      final semantics = tester.ensureSemantics();
      final h = await abierto(tester, sitios: sitiosPantalla);
      await h.escribir(tester, 'santafe');
      expect(
        tester.getSemantics(find.text(atribucion)),
        matchesSemantics(label: atribucion),
      );
      semantics.dispose();
    });
  });

  group('TalkBack and Escuchar', () {
    testWidgets('one node per sitio row, each variant', (tester) async {
      final semantics = tester.ensureSemantics();
      final h = await abierto(tester, sitios: sitiosPantalla);
      await h.escribir(tester, 'teatro libre');
      expect(
        tester.getSemantics(fila(teatroLibre.id)),
        matchesSemantics(
          label: 'Lugar. Teatro Libre, teatro. Paradero más cercano: Calle 72.',
          isButton: true,
          hasTapAction: true,
        ),
      );
      await h.escribir(tester, 'santafe');
      expect(
        tester.getSemantics(fila(santafe.id)),
        matchesSemantics(
          label:
              'Lugar. Centro Comercial Santafé, centro comercial. Paradero '
              'más cercano: Portal Norte, a 5 minutos a pie.',
          isButton: true,
          hasTapAction: true,
        ),
      );
      await h.escribir(tester, 'arrayanes');
      expect(
        tester.getSemantics(fila(lejano.id)),
        matchesSemantics(
          label:
              'Lugar. Club Campestre Los Arrayanes del Norte, escenario '
              'deportivo. Paradero más cercano: Portal Norte, a 1,6 '
              'kilómetros.',
          isButton: true,
          hasTapAction: true,
        ),
      );
      semantics.dispose();
    });

    testWidgets('an end that is a sitio', (tester) async {
      final semantics = tester.ensureSemantics();
      final h = await abierto(tester, sitios: sitiosPantalla);
      await h.escribir(tester, 'santafe');
      await h.elegir(tester, santafe.id);
      expect(
        tester.getSemantics(find.byKey(const ValueKey('rutas-fila-hasta'))),
        matchesSemantics(
          label: 'Hasta, Centro Comercial Santafé, paradero Portal Norte',
          isButton: true,
          hasTapAction: true,
        ),
      );
      await tester.tap(find.byKey(const ValueKey('rutas-intercambiar')));
      await tester.pumpAndSettle();
      expect(
        tester.getSemantics(find.byKey(const ValueKey('rutas-fila-desde'))),
        matchesSemantics(
          label: 'Desde, Centro Comercial Santafé, paradero Portal Norte',
          isButton: true,
          hasTapAction: true,
        ),
      );
      semantics.dispose();
    });

    testWidgets('Escuchar reads the ends, the last walk and «Llegas a»', (
      tester,
    ) async {
      final h = await abierto(tester, sitios: sitiosPantalla);
      await h.escribir(tester, 'santafe');
      await h.elegir(tester, santafe.id);
      await tester.tap(find.byKey(const ValueKey('rutas-escuchar')));
      await tester.pumpAndSettle();
      final leido = h.speaker.spoken.last;
      expect(
        leido,
        startsWith(
          'Desde Calle 72, el paradero más cercano a ti, hasta Centro '
          'Comercial Santafé, paradero Portal Norte.',
        ),
      );
      expect(
        leido,
        contains(
          'Camina unos 5 minutos hasta Centro Comercial '
          'Santafé.',
        ),
      );
      expect(leido, contains('Llegas a Centro Comercial Santafé.'));
    });

    testWidgets('Escuchar reads a sitio row as TalkBack does', (tester) async {
      final h = await abierto(tester, sitios: sitiosPantalla);
      await h.escribir(tester, 'teatro libre');
      await tester.tap(find.byKey(const ValueKey('rutas-escuchar')));
      await tester.pumpAndSettle();
      expect(
        h.speaker.spoken.last,
        contains(
          'Lugar. Teatro Libre, teatro. Paradero más cercano: Calle 72.',
        ),
      );
    });

    testWidgets('Escuchar reads the empty search for the places state', (
      tester,
    ) async {
      final h = await abierto(tester, estado: SitiosEstado.sinDatos);
      await tester.tap(find.byKey(const ValueKey('rutas-escuchar')));
      await tester.pumpAndSettle();
      expect(h.speaker.spoken.last, endsWith('$vacioSinLugares $sinBajar'));
    });
  });

  group('large text', () {
    Future<void> recorrer(WidgetTester tester, RutasHarness h) async {
      expect(tester.takeException(), isNull);
      for (final texto in ['arrayanes', 'fundacion', 'santafe', 'xyzzy']) {
        await h.escribir(tester, texto);
        expect(tester.takeException(), isNull);
      }
      await h.escribir(tester, 'arrayanes');
      expect(
        tester.getSize(
          find.byKey(const ValueKey('rutas-sitio-marca-osm-w700')),
        ),
        const Size(44, 36),
      );
      await h.escribir(tester, 'fundacion');
      await h.elegir(tester, largo.id);
      expect(tester.takeException(), isNull);
      await tester.tap(find.byKey(const ValueKey('rutas-intercambiar')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }

    for (final theme in [ThemeChoice.light, ThemeChoice.dark]) {
      testWidgets('Máxima at 360 dp, ${theme.name}: nothing overflows', (
        tester,
      ) async {
        final h = await abierto(
          tester,
          sitios: sitiosPantalla,
          recientes: [santafe.id, 'troncal-02000'],
          textSize: TextSize.max,
          theme: theme,
        );
        await recorrer(tester, h);
        expect(rutas(), findsOne);
      });

      testWidgets('Máxima, no places and the download failed, ${theme.name}', (
        tester,
      ) async {
        final h = await abierto(
          tester,
          estado: SitiosEstado.sinDatos,
          textSize: TextSize.max,
          theme: theme,
        );
        expect(find.text(sinBajar), findsOne);
        await h.escribir(tester, 'unicentro');
        expect(tester.takeException(), isNull);
      });

      testWidgets('the phone\'s own scale at 2.0, ${theme.name}', (
        tester,
      ) async {
        tester.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final h = await abierto(
          tester,
          sitios: sitiosPantalla,
          recientes: [santafe.id],
          theme: theme,
        );
        await recorrer(tester, h);
      });
    }
  });
}
