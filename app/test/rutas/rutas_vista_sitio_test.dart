import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:mirador/src/lugares/sitio.dart';
import 'package:mirador/src/paraderos/geo.dart';
import 'package:mirador/src/paraderos/paradero.dart';
import 'package:mirador/src/paraderos/salidas_models.dart';
import 'package:mirador/src/rutas/rutas_copy.dart';
import 'package:mirador/src/rutas/rutas_models.dart';
import 'package:mirador/src/rutas/rutas_vista.dart';

import 'rutas_fakes.dart';
import 'rutas_json.dart';

void main() {
  late ParaderosIndex index;
  late Paradero calle72;
  late Paradero portal;
  late Paradero calle127A;
  final opciones = parseRutas(jsonEncode(rutasBody())).opciones;

  setUpAll(() async {
    index = await rutasIndex();
    Paradero stop(String id) => index.paraderos.firstWhere((p) => p.id == id);
    calle72 = stop('troncal-07009');
    portal = stop('troncal-02000');
    calle127A = stop('zonal-300A00');
  });

  List<OpcionVista> vistas(
    Sitio sitio, {
    List<RutaOpcion>? de,
    Paradero? hasta,
  }) => opcionesAlcanzables(
    de ?? opciones,
    ahora: utc(21, 0),
    desde: calle72,
    hasta: hasta ?? portal,
    hastaSitio: sitio,
    index: index,
  );

  OpcionVista ruta(List<OpcionVista> v, String r) =>
      v.firstWhere((o) => o.opcion.buses.first.ruta == r);

  group('«Hasta» a sitio with a walk', () {
    test('after «Bájate en», the walk, then «Llegas a» the sitio', () {
      final j23 = ruta(vistas(santafe), 'J23');
      expect(j23.pasos.map((p) => p.tipo), [
        PasoTipo.sube,
        PasoTipo.baja,
        PasoTipo.camina,
        PasoTipo.llega,
      ]);
      expect(j23.pasos[1].lugar, 'Portal Norte');
      expect(j23.pasos[2].minutos, 5);
      expect(j23.pasos[2].lugar, 'Centro Comercial Santafé');
      expect(
        caminaTexto(j23.pasos[2]),
        'Camina unos 5 min hasta Centro Comercial Santafé',
      );
      expect(j23.pasos.last.lugar, 'Centro Comercial Santafé');
      expect(j23.pasos.last.hora, utc(21, 55));
      expect(
        pasoHablado(j23.pasos.last, 4, 4),
        'Paso 4 de 4. ${horaCorta(utc(21, 55))}. '
        'Llegas a Centro Comercial Santafé.',
      );
    });

    test('the total, the arrival and «a pie» include the walk', () {
      final j23 = ruta(vistas(santafe), 'J23');
      expect(j23.llegada, utc(21, 55));
      expect(j23.totalMinutos, 54);
      expect(j23.caminata, 5);
    });

    test('a trailing walk from the API is replaced', () {
      const cerca127 = Sitio(
        id: 'osm-n600',
        nombre: 'Clínica del Country',
        tipo: 'centro_medico',
        punto: GeoPoint(4.706497, -74.0496),
      );
      final opcion = RutaOpcion(
        sale: utc(21, 9),
        llega: utc(21, 26),
        transbordos: 0,
        caminata: 3,
        tramos: [
          TramoBus(
            ruta: 'B13',
            sube: ParadaRuta(
              id: 'troncal-07009',
              nombre: 'Calle 72',
              hora: utc(21, 9),
            ),
            baja: ParadaRuta(
              id: 'troncal-09100',
              nombre: 'Calle 127',
              hora: utc(21, 23),
            ),
            paradas: 6,
          ),
          const TramoCaminar(
            minutos: 3,
            hasta: ParadaRuta(id: 'zonal-300A00', nombre: 'Calle 127A'),
          ),
        ],
      );
      final v = vistas(cerca127, de: [opcion], hasta: calle127A).single;
      expect(v.pasos.map((p) => (p.tipo, p.lugar, p.minutos)), [
        (PasoTipo.sube, 'Calle 72', null),
        (PasoTipo.baja, 'Calle 127', null),
        (PasoTipo.camina, 'Clínica del Country', 5),
        (PasoTipo.llega, 'Clínica del Country', null),
      ]);
      expect(v.llegada, utc(21, 28));
      expect(v.pasos.last.hora, utc(21, 28));
      expect(v.caminata, 5);
      expect(v.totalMinutos, 19);
    });
  });

  group('the alighting stop has no id', () {
    test('the walk is from the stop sent, after the API\'s last leg', () {
      final b13 = ruta(vistas(santafe), 'B13');
      expect(b13.pasos.map((p) => p.tipo), [
        PasoTipo.camina,
        PasoTipo.sube,
        PasoTipo.baja,
        PasoTipo.camina,
        PasoTipo.sube,
        PasoTipo.baja,
        PasoTipo.camina,
        PasoTipo.llega,
      ]);
      expect(b13.pasos[6].minutos, 5);
      expect(b13.pasos[6].lugar, 'Centro Comercial Santafé');
      expect(b13.llegada, utc(21, 52));
      expect(b13.pasos.last.hora, utc(21, 52));
      expect(b13.caminata, 12);
      expect(b13.totalMinutos, 43);
    });

    test('a trailing API walk stays, the sitio walk comes after it', () {
      const norte127A = Sitio(
        id: 'osm-n700',
        nombre: 'Hacienda Santa Bárbara',
        tipo: 'centro_comercial',
        punto: GeoPoint(4.707597, -74.05),
      );
      final opcion = RutaOpcion(
        sale: utc(21, 9),
        llega: utc(21, 26),
        transbordos: 0,
        caminata: 3,
        tramos: [
          TramoBus(
            ruta: 'B13',
            sube: ParadaRuta(nombre: 'Calle 72', hora: utc(21, 9)),
            baja: ParadaRuta(nombre: 'Calle 127', hora: utc(21, 23)),
            paradas: 6,
          ),
          const TramoCaminar(
            minutos: 3,
            hasta: ParadaRuta(id: 'zonal-300A00', nombre: 'Calle 127A'),
          ),
        ],
      );
      final v = vistas(norte127A, de: [opcion], hasta: calle127A).single;
      expect(v.pasos.map((p) => (p.tipo, p.lugar, p.minutos)), [
        (PasoTipo.sube, 'Calle 72', null),
        (PasoTipo.baja, 'Calle 127', null),
        (PasoTipo.camina, 'Calle 127A', 3),
        (PasoTipo.camina, 'Hacienda Santa Bárbara', 5),
        (PasoTipo.llega, 'Hacienda Santa Bárbara', null),
      ]);
      expect(v.llegada, utc(21, 31));
      expect(v.caminata, 8);
    });
  });

  group('walk-only option', () {
    test('one walk line: the API minutes plus the sitio walk', () {
      final aPie = RutaOpcion(
        sale: utc(21, 0),
        llega: utc(21, 12),
        transbordos: 0,
        caminata: 12,
        tramos: const [
          TramoCaminar(
            minutos: 12,
            hasta: ParadaRuta(id: 'troncal-02000', nombre: 'Portal Norte'),
          ),
        ],
      );
      final v = vistas(santafe, de: [aPie]).single;
      expect(v.pasos.map((p) => (p.tipo, p.lugar, p.minutos)), [
        (PasoTipo.camina, 'Centro Comercial Santafé', 17),
        (PasoTipo.llega, 'Centro Comercial Santafé', null),
      ]);
      expect(v.llegada, utc(21, 17));
      expect(v.pasos.last.hora, utc(21, 17));
      expect(v.caminata, 17);
      expect(v.totalMinutos, 17);
    });
  });

  group('«Hasta» a sitio with no walk', () {
    for (final sitio in [mazuren, fontanar]) {
      test('${sitio.tipo}: only «Llegas a» at the API arrival', () {
        final j23 = ruta(vistas(sitio), 'J23');
        expect(j23.pasos.map((p) => (p.tipo, p.lugar)), [
          (PasoTipo.sube, 'Calle 72'),
          (PasoTipo.baja, 'Portal Norte'),
          (PasoTipo.llega, sitio.nombre),
        ]);
        expect(j23.llegada, utc(21, 50));
        expect(j23.pasos.last.hora, utc(21, 50));
        expect(j23.caminata, 0);
        final b13 = ruta(vistas(sitio), 'B13');
        expect(b13.pasos.where((p) => p.lugar == sitio.nombre), hasLength(1));
        expect(b13.llegada, utc(21, 47));
        expect(b13.caminata, 7);
      });
    }

    test('a walk of 2 min or less is not added', () {
      const junto = Sitio(
        id: 'osm-n800',
        nombre: 'Biblioteca Portal',
        tipo: 'biblioteca',
        punto: GeoPoint(4.755973, -74.046045),
      );
      final j23 = ruta(vistas(junto), 'J23');
      expect(j23.pasos.map((p) => p.tipo), [
        PasoTipo.sube,
        PasoTipo.baja,
        PasoTipo.llega,
      ]);
      expect(j23.llegada, utc(21, 50));
    });
  });

  test('without a sitio the steps stay as before', () {
    final antes = opcionesAlcanzables(
      opciones,
      ahora: utc(21, 0),
      desde: calle72,
      hasta: portal,
      index: index,
    );
    final j23 = ruta(antes, 'J23');
    expect(j23.pasos.map((p) => p.tipo), [PasoTipo.sube, PasoTipo.llega]);
    expect(j23.pasos.last.lugar, 'Portal Norte');
  });
}
