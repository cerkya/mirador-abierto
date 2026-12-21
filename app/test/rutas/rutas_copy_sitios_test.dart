import 'package:flutter_test/flutter_test.dart';
import 'package:mirador/src/lugares/sitio.dart';
import 'package:mirador/src/paraderos/geo.dart';
import 'package:mirador/src/paraderos/paradero.dart';
import 'package:mirador/src/rutas/rutas_copy.dart';
import 'package:mirador/src/rutas/rutas_state.dart';
import 'package:mirador/src/rutas/rutas_vista.dart';

const nbsp = '\u00A0';

Paradero p(String id, String nombre, GeoPoint punto) =>
    Paradero(id: id, nombre: nombre, tipo: ParaderoTipo.troncal, punto: punto);

void main() {
  const portal = GeoPoint(4.754623, -74.046045);
  final portalNorte = p('troncal-02000', 'Portal Norte', portal);
  final brSucre = p('zonal-1', 'Br. Sucre', const GeoPoint(4.6, -74.05));
  final santafe = const Sitio(
    id: 'osm-w100',
    nombre: 'Centro Comercial Santafé',
    tipo: 'centro_comercial',
    punto: GeoPoint(4.75822, -74.046045),
  );
  final unal = const Sitio(
    id: 'osm-r10307846',
    nombre: 'Universidad Nacional de Colombia',
    tipo: 'universidad',
    punto: GeoPoint(4.637826, -74.084724),
    radio: 600,
    alias: ['la nacho', 'unal'],
  );
  final hospital = const Sitio(
    id: 'osm-n1',
    nombre: 'Hospital Universitario San Ignacio',
    tipo: 'hospital',
    punto: GeoPoint(4.666, -74.066),
  );

  test('field placeholder «Lugar, estación o paradero» (26 chars)', () {
    expect(dondeVasCampo, 'Lugar, estación o paradero');
    expect(dondeVasCampo.length, 26);
  });

  test('privacy line', () {
    expect(
      rutasPrivacidad,
      'Lo que escribes se queda en tu teléfono. Solo enviamos el código de '
      'dos paraderos: si eliges un lugar, el del paradero más cercano.',
    );
  });

  test('search empty, places on the phone', () {
    expect(
      rutasBuscarVacioDe(SitiosEstado.listo).single,
      'Escribe un lugar, una estación, un paradero o un cruce. Por ejemplo: '
      'Hospital San Ignacio, Portal Norte, o calle 72 con 11.',
    );
  });

  test(
    'search empty, downloading the first time: the old text, nothing else',
    () {
      expect(rutasBuscarVacioDe(SitiosEstado.cargando), [
        'Escribe una estación, un paradero o un cruce. Por ejemplo: '
            'Portal Norte, o calle 72 con 11.',
      ]);
    },
  );

  test('search empty, download failed or offline', () {
    expect(rutasBuscarVacioDe(SitiosEstado.sinDatos), [
      'Escribe una estación, un paradero o un cruce. Por ejemplo: '
          'Portal Norte, o calle 72 con 11.',
      'Aún no pudimos bajar la lista de lugares. Con conexión, se baja sola.',
    ]);
  });

  test('no match, places on the phone', () {
    expect(
      rutasSinCoincidencia('xyzzy', SitiosEstado.listo),
      'No encontramos “xyzzy”. Prueba con otro nombre, o con una estación, '
      'un paradero o un cruce cercano. Todavía no buscamos direcciones.',
    );
  });

  test('no match, places not on the phone', () {
    expect(
      rutasSinCoincidencia('xyzzy', SitiosEstado.sinDatos),
      'No encontramos “xyzzy”. La lista de lugares aún no está en tu '
      'teléfono: conéctate a internet y vuelve a intentar, o busca una '
      'estación, un paradero o un cruce.',
    );
  });

  test('the old no-match text is gone from both variants', () {
    for (final e in SitiosEstado.values) {
      expect(rutasSinCoincidencia('x', e), isNot(contains('ni lugares')));
    }
  });

  test(
    'sitio row detail: «{Categoría} · paradero {paradero}, a {N} min a pie»',
    () {
      final lugar = LugarEncontrado(portalNorte, sitio: santafe, metros: 400);
      expect(
        sitioDetalle(santafe, lugar),
        'Centro comercial$nbsp· paradero Portal Norte, '
        'a${nbsp}5${nbsp}min${nbsp}a${nbsp}pie',
      );
      expect(
        sitioDetalle(santafe, lugar).replaceAll(nbsp, ' '),
        'Centro comercial · paradero Portal Norte, a 5 min a pie',
      );
    },
  );

  test('row detail hides the minutes at a walk of 2 min or less', () {
    final lugar = LugarEncontrado(portalNorte, sitio: santafe, metros: 160);
    expect(
      sitioDetalle(santafe, lugar).replaceAll(nbsp, ' '),
      'Centro comercial · paradero Portal Norte',
    );
  });

  test(
    'sitio row detail, far: «… · el paradero más cercano queda a 1,6 km»',
    () {
      final lugar = LugarEncontrado(portalNorte, sitio: santafe, metros: 1600);
      expect(
        sitioDetalle(santafe, lugar).replaceAll(nbsp, ' '),
        'Centro comercial · el paradero más cercano queda a 1,6 km',
      );
    },
  );

  test('caption under an end: «Paradero {paradero}»', () {
    expect(paraderoDeSitio(portalNorte), 'Paradero Portal Norte');
  });

  test('last walk: «Camina unos {N} min hasta {lugar}»', () {
    final paso = const PasoRuta(
      PasoTipo.camina,
      lugar: 'Museo del Chicó',
      minutos: 4,
    );
    expect(
      caminaTexto(paso).replaceAll(nbsp, ' '),
      'Camina unos 4 min hasta Museo del Chicó',
    );
    expect(
      pasoHablado(paso, 5, 6),
      'Paso 5 de 6. Camina unos 4 minutos hasta Museo del Chicó.',
    );
    final llega = const PasoRuta(
      PasoTipo.llega,
      lugar: 'Museo del Chicó',
      hora: null,
    );
    expect(pasoHablado(llega, 6, 6), 'Paso 6 de 6. Llegas a Museo del Chicó.');
  });

  test('same stop, one end is a sitio', () {
    expect(
      rutasMismoParaderoDe(const RutasState(hastaSitio: museoShim)),
      'Museo del Chicó queda junto al paradero de donde sales. '
      'Llegas caminando.',
    );
  });

  test('same stop, the sitio is in «Desde»: the stop is next to it', () {
    expect(
      rutasMismoParaderoDe(
        RutasState(desdeSitio: museoShim, hasta: portalNorte),
      ),
      'Portal Norte queda junto a Museo del Chicó. Llegas caminando.',
    );
  });

  test('same stop, both ends are sitios', () {
    expect(
      rutasMismoParaderoDe(
        const RutasState(desdeSitio: museoShim, hastaSitio: museoShim),
      ),
      'Estos dos lugares quedan junto al mismo paradero. Llegas caminando.',
    );
  });

  test('no route, an end is a sitio, with «Cambiar destino»', () {
    expect(
      rutasSinRutaDe(const RutasState(hastaSitio: museoShim)),
      'No encontramos una ruta en bus para este viaje. Prueba con una '
      'estación o un paradero cercano.',
    );
    expect(rutasCambiarDestino, 'Cambiar destino');
  });

  test('walking wins, destination is a sitio', () {
    expect(
      rutasAPieDe(const RutasState(hastaSitio: museoShim)),
      'Museo del Chicó está cerca. Llegas más rápido caminando.',
    );
  });

  test('out of coverage, destination is a sitio, with «Cambiar destino»', () {
    expect(
      rutasFueraDe(const RutasState(hastaSitio: museoShim)),
      'Todavía no tenemos rutas cerca de Museo del Chicó. Prueba con una '
      'estación o un paradero cercano.',
    );
  });

  test('attribution line', () {
    expect(
      rutasAtribucionLugares,
      'Lugares: © colaboradores de OpenStreetMap, openstreetmap.org/copyright',
    );
  });

  test(
    'TalkBack row: «Lugar. {nombre}, {categoría}. Paradero más cercano: …»',
    () {
      final cerca = LugarEncontrado(brSucre, sitio: hospital, metros: 99);
      expect(
        sitioHablado(hospital, cerca),
        'Lugar. Hospital Universitario San Ignacio, hospital. Paradero más '
        'cercano: Br. Sucre.',
      );
      final conPaseo = LugarEncontrado(
        portalNorte,
        sitio: santafe,
        metros: 400,
      );
      expect(
        sitioHablado(santafe, conPaseo),
        'Lugar. Centro Comercial Santafé, centro comercial. Paradero más '
        'cercano: Portal Norte, a 5 minutos a pie.',
      );
      final lejos = LugarEncontrado(portalNorte, sitio: santafe, metros: 1600);
      expect(
        sitioHablado(santafe, lejos),
        'Lugar. Centro Comercial Santafé, centro comercial. Paradero más '
        'cercano: Portal Norte, a 1,6 kilómetros.',
      );
      final unalCerca = LugarEncontrado(brSucre, sitio: unal, metros: 0);
      expect(
        sitioHablado(unal, unalCerca),
        'Lugar. Universidad Nacional de Colombia, universidad. Paradero más '
        'cercano: Br. Sucre.',
      );
    },
  );

  test('an end as it is read: «Hasta, {lugar}, paradero {stop}»', () {
    expect(
      extremoHablado(brSucre, hospital),
      'Hospital Universitario San Ignacio, paradero Br. Sucre',
    );
  });

  test('unknown tipo reads «Lugar»', () {
    expect(categoriaSitio('granja'), 'Lugar');
    expect(categoriaSitio(''), 'Lugar');
  });

  test('every category of 1A has its label', () {
    final tabla = {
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
    for (final e in tabla.entries) {
      expect(categoriaSitio(e.key), e.value, reason: e.key);
    }
  });
}

const museoShim = Sitio(
  id: 'osm-n400',
  nombre: 'Museo del Chicó',
  tipo: 'museo',
  punto: GeoPoint(4.6618, -74.06),
);
