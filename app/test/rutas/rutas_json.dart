DateTime utc(int hour, int minute, [int second = 0]) =>
    DateTime.utc(2026, 12, 10, hour, minute, second);

String _iso(int hour, int minute) => utc(hour, minute).toIso8601String();

Map<String, Object?> caminar(int minutos, String? id, String nombre) => {
  'tipo': 'caminar',
  'minutos': minutos,
  'metros': minutos * 75,
  'hasta': {'id': ?id, 'nombre': nombre},
};

Map<String, Object?> bus(
  String ruta,
  String? servicio,
  String hacia, {
  required (String?, String, int, int) sube,
  required (String?, String, int, int) baja,
  required int paradas,
}) => {
  'tipo': 'bus',
  'ruta': ruta,
  'servicio': ?servicio,
  'hacia': hacia,
  'sube': {'id': ?sube.$1, 'nombre': sube.$2, 'hora': _iso(sube.$3, sube.$4)},
  'baja': {'id': ?baja.$1, 'nombre': baja.$2, 'hora': _iso(baja.$3, baja.$4)},
  'paradas': paradas,
};

Map<String, Object?> opcion({
  required (int, int) sale,
  required (int, int) llega,
  required int transbordos,
  required int caminata,
  required List<Map<String, Object?>> tramos,
}) => {
  'sale': _iso(sale.$1, sale.$2),
  'llega': _iso(llega.$1, llega.$2),
  'transbordos': transbordos,
  'caminata': caminata,
  'tramos': tramos,
};

/// B13 then BD237 arriving 21:47 UTC; J23 boarding at 21:01; B74 at 21:14.
Map<String, Object?> rutasBody({String servicio = 'troncal'}) => {
  'fuente': 'horario',
  'generado': '2026-12-10T21:00:00.000Z',
  'opciones': [
    opcion(
      sale: (21, 5),
      llega: (21, 47),
      transbordos: 1,
      caminata: 7,
      tramos: [
        caminar(4, 'troncal-07009', 'Calle 72'),
        bus(
          'B13',
          servicio,
          'Portal Norte',
          sube: ('troncal-07009', 'Calle 72', 21, 9),
          baja: ('troncal-09100', 'Calle 127', 21, 23),
          paradas: 6,
        ),
        caminar(3, 'zonal-300A00', 'Calle 127A'),
        bus(
          'BD237',
          'zonal',
          'Portal Norte',
          sube: ('zonal-300A00', 'Calle 127A', 21, 30),
          baja: (null, 'Portal Norte', 21, 47),
          paradas: 9,
        ),
      ],
    ),
    opcion(
      sale: (21, 1),
      llega: (21, 50),
      transbordos: 0,
      caminata: 0,
      tramos: [
        bus(
          'J23',
          'troncal',
          'Portal Norte',
          sube: ('troncal-07009', 'Calle 72', 21, 1),
          baja: ('troncal-02000', 'Portal Norte', 21, 50),
          paradas: 10,
        ),
      ],
    ),
    opcion(
      sale: (21, 10),
      llega: (21, 55),
      transbordos: 0,
      caminata: 4,
      tramos: [
        caminar(4, 'troncal-07009', 'Calle 72'),
        bus(
          'B74',
          'alimentador',
          'Portal Norte',
          sube: ('troncal-07009', 'Calle 72', 21, 14),
          baja: ('troncal-02000', 'Portal Norte', 21, 55),
          paradas: 8,
        ),
      ],
    ),
  ],
};

Map<String, Object?> sinOpciones(String motivo) => {
  'fuente': 'horario',
  'generado': '2026-12-10T21:00:00.000Z',
  'opciones': <Object>[],
  'motivo': motivo,
};
