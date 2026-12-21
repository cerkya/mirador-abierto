import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:mirador/src/paraderos/geo.dart';
import 'package:mirador/src/paraderos/paradero.dart';
import 'package:mirador/src/rutas/rutas_copy.dart';
import 'package:mirador/src/rutas/rutas_models.dart';
import 'package:mirador/src/rutas/rutas_vista.dart';

import 'rutas_fakes.dart';
import 'rutas_json.dart';

void main() {
  late ParaderosIndex index;
  late Paradero calle72;
  late Paradero portal;
  final opciones = parseRutas(jsonEncode(rutasBody())).opciones;

  setUpAll(() async {
    index = await rutasIndex();
    calle72 = index.paraderos.firstWhere((p) => p.id == 'troncal-07009');
    portal = index.paraderos.firstWhere((p) => p.id == 'troncal-02000');
  });

  List<OpcionVista> vistas(DateTime ahora, {GeoPoint? persona}) =>
      opcionesAlcanzables(
        opciones,
        ahora: ahora,
        desde: calle72,
        hasta: portal,
        persona: persona,
        index: index,
      );

  group('catchable from the person', () {
    test('an option boarding before now + walk is not shown', () {
      final shown = vistas(utc(21, 0), persona: personaCalle72);
      expect(shown.map((v) => v.opcion.buses.first.ruta), ['B13', 'B74']);
    });

    test('«Sal a las» is boarding minus the walk from the person', () {
      const lejos = GeoPoint(4.6618, -74.0600);
      final walk = walkingMinutes(haversineMeters(lejos, calle72.punto));
      expect(walk, 6);
      final first = vistas(utc(21, 0), persona: lejos).first;
      expect(first.salDesdeTi, isTrue);
      expect(first.inicio, utc(21, 9).subtract(const Duration(minutes: 6)));
      expect(first.totalMinutos, 44);
      expect(first.caminata, 7 - 4 + 6);
      final camina = first.pasos.first;
      expect(camina.tipo, PasoTipo.camina);
      expect(camina.minutos, 6);
      expect(camina.lugar, 'Calle 72');
    });

    test('the total adds up from the leave time to the arrival', () {
      for (final v in vistas(utc(21, 0), persona: personaCalle72)) {
        expect(
          v.inicio.add(Duration(minutes: v.totalMinutos)),
          v.llegada,
          reason: v.opcion.buses.first.ruta,
        );
      }
    });

    test('the minutes match the shown times when the times carry seconds', () {
      final bus = TramoBus(
        ruta: 'B16',
        sube: ParadaRuta(nombre: 'Calle 72', hora: utc(21, 10, 40)),
        baja: ParadaRuta(nombre: 'Portal Norte', hora: utc(21, 35, 10)),
        paradas: 4,
      );
      final vista = opcionesAlcanzables(
        [
          RutaOpcion(
            sale: utc(21, 10, 40),
            llega: utc(21, 35, 10),
            transbordos: 0,
            caminata: 0,
            tramos: [bus],
          ),
        ],
        ahora: utc(21, 0),
        desde: calle72,
        hasta: portal,
        index: index,
      ).single;
      expect(vista.totalMinutos, 25);
      expect(subeDetalle(bus), endsWith('25\u00A0min'));
    });

    test('earliest arrival first', () {
      final shown = vistas(utc(21, 0), persona: personaCalle72);
      expect(shown.first.llegada.isBefore(shown.last.llegada), isTrue);
    });
  });

  group('with a chosen «Desde»', () {
    test('there is no access walk: «Sale a las» the boarding time', () {
      final shown = vistas(utc(21, 0));
      final j23 = shown.firstWhere((v) => v.opcion.buses.first.ruta == 'J23');
      expect(j23.salDesdeTi, isFalse);
      expect(j23.inicio, utc(21, 1));
      expect(j23.totalMinutos, 49);
    });

    test('options that left drop as the clock moves', () {
      expect(vistas(utc(21, 0)), hasLength(3));
      expect(vistas(utc(21, 6)).map((v) => v.opcion.buses.first.ruta), [
        'B13',
        'B74',
      ]);
      expect(vistas(utc(21, 10)).map((v) => v.opcion.buses.first.ruta), [
        'B74',
      ]);
      expect(vistas(utc(21, 15)), isEmpty);
    });

    test('a walk the answer starts with is listed, the time is the bus', () {
      final b13 = vistas(utc(21, 0)).first;
      expect(b13.salDesdeTi, isFalse);
      expect(b13.inicio, utc(21, 9));
      expect(b13.totalMinutos, 38);
      expect(b13.pasos.first.tipo, PasoTipo.camina);
      expect(b13.pasos.first.minutos, 4);
    });
  });

  group('steps', () {
    test('walk, board, alight, walk, board, arrive', () {
      final first = vistas(utc(21, 0)).first;
      expect(first.pasos.map((p) => p.tipo), [
        PasoTipo.camina,
        PasoTipo.sube,
        PasoTipo.baja,
        PasoTipo.camina,
        PasoTipo.sube,
        PasoTipo.llega,
      ]);
      expect(first.pasos.last.lugar, 'Portal Norte');
      expect(first.pasos.last.hora, utc(21, 47));
      expect(first.pasos[1].bus!.ruta, 'B13');
      expect(first.pasos[2].lugar, 'Calle 127');
    });

    test('the last «Bájate en» is dropped when it names the destination', () {
      final j23 = vistas(
        utc(21, 0),
      ).firstWhere((v) => v.opcion.buses.first.ruta == 'J23');
      expect(j23.pasos.map((p) => p.tipo), [PasoTipo.sube, PasoTipo.llega]);
    });

    test('it is dropped too when the API spells the destination otherwise', () {
      final vista = opcionesAlcanzables(
        [
          RutaOpcion(
            sale: utc(21, 9),
            llega: utc(21, 40),
            transbordos: 0,
            caminata: 0,
            tramos: [
              TramoBus(
                ruta: 'B74',
                sube: ParadaRuta(nombre: 'Calle 72', hora: utc(21, 9)),
                baja: ParadaRuta(
                  id: 'troncal-02000',
                  nombre: 'Portal Norte - Unicervantes',
                  hora: utc(21, 40),
                ),
                paradas: 8,
              ),
            ],
          ),
        ],
        ahora: utc(21, 0),
        desde: calle72,
        hasta: portal,
        index: index,
      ).single;
      expect(vista.pasos.map((p) => p.tipo), [PasoTipo.sube, PasoTipo.llega]);
    });

    test('a walk of 2 min or less between same-name stops is not listed', () {
      final corta = RutaOpcion(
        sale: utc(21, 9),
        llega: utc(21, 40),
        transbordos: 1,
        caminata: 2,
        tramos: [
          TramoBus(
            ruta: 'B13',
            hacia: 'Portal Norte',
            sube: ParadaRuta(nombre: 'Calle 72', hora: utc(21, 9)),
            baja: ParadaRuta(nombre: 'Calle 127', hora: utc(21, 20)),
            paradas: 5,
          ),
          const TramoCaminar(
            minutos: 2,
            hasta: ParadaRuta(nombre: 'Calle 127'),
          ),
          TramoBus(
            ruta: 'C30',
            hacia: 'Portal Norte',
            sube: ParadaRuta(nombre: 'Calle 127', hora: utc(21, 25)),
            baja: ParadaRuta(nombre: 'Portal Norte', hora: utc(21, 40)),
            paradas: 3,
          ),
        ],
      );
      final vista = opcionesAlcanzables(
        [corta],
        ahora: utc(21, 0),
        desde: calle72,
        hasta: portal,
        index: index,
      ).single;
      expect(vista.pasos.where((p) => p.tipo == PasoTipo.camina), isEmpty);
    });
    test('a walk-only trip arrives after the walk minutes it shows', () {
      final aPie = RutaOpcion(
        sale: utc(21, 0),
        llega: utc(21, 0).add(const Duration(minutes: 6, seconds: 30)),
        transbordos: 0,
        caminata: 7,
        tramos: const [
          TramoCaminar(minutos: 7, hasta: ParadaRuta(nombre: 'Portal Norte')),
        ],
      );
      final ahora = utc(21, 0).add(const Duration(seconds: 10));
      final vista = opcionesAlcanzables(
        [aPie],
        ahora: ahora,
        desde: calle72,
        hasta: portal,
        index: index,
      ).single;
      expect(vista.pasos.first.minutos, 7);
      expect(minutosEntre(vista.inicio, vista.llegada), 7);
      expect(vista.llegada, ahora.add(const Duration(minutes: 7)));
    });
  });
}
