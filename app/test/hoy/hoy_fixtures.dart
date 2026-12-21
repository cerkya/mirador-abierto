import 'dart:convert';
import 'dart:typed_data';

const decretoUrl =
    'https://www.alcaldiabogota.gov.co/sisjur/normas/Norma1.jsp?i=191872';

Map<String, Object?> reglasJson({
  List<Map<String, Object?>>? reglas,
  String revisado = '2026-11-30',
}) => {
  'ciudad': 'Bogotá',
  'revisado': revisado,
  'reglas': reglas ?? [particularJson(), taxiJson(), motoJson()],
};

Map<String, Object?> particularJson({
  String vigenteDesde = '2025-12-22',
  Map<String, Object?>? esquema,
}) => {
  'vehiculo': 'particular',
  'vigenteDesde': vigenteDesde,
  'fuente': {
    'nombre': 'Decreto Distrital 652 de 2025, artículos 226, 227 y 230',
    'url': decretoUrl,
  },
  'calendario': 'https://bogota.gov.co/calendario',
  'horario': {
    'dias': [1, 2, 3, 4, 5],
    'desde': '06:00',
    'hasta': '21:00',
  },
  'esquema':
      esquema ??
      {
        'tipo': 'par-impar',
        'festivos': 'sin-medida',
        'restringidosDiaPar': [1, 2, 3, 4, 5],
        'restringidosDiaImpar': [6, 7, 8, 9, 0],
      },
};

Map<String, Object?> taxiJson({
  String vigenteDesde = '2025-12-22',
  Map<String, Object?>? esquema,
}) => {
  'vehiculo': 'taxi',
  'vigenteDesde': vigenteDesde,
  'fuente': {
    'nombre': 'Decreto Distrital 652 de 2025, artículos 260 y 261',
    'url': decretoUrl,
  },
  'calendario': 'https://bogota.gov.co/calendario',
  'horario': {
    'dias': [1, 2, 3, 4, 5, 6],
    'desde': '05:30',
    'hasta': '21:00',
  },
  'esquema':
      esquema ??
      {
        'tipo': 'rotacion',
        'festivos': 'sin-medida',
        'pares': [
          [1, 2],
          [3, 4],
          [5, 6],
          [7, 8],
          [9, 0],
        ],
        'diasQueAvanzan': [1, 2, 3, 4, 5, 6],
        'ancla': {
          'fecha': '2026-10-01',
          'par': [5, 6],
        },
      },
};

Map<String, Object?> motoJson() => {
  'vehiculo': 'moto',
  'vigenteDesde': '2025-12-22',
  'fuente': {
    'nombre': 'Decreto Distrital 652 de 2025, artículo 230, numeral 11',
    'url': decretoUrl,
  },
  'esquema': {'tipo': 'exento'},
};

String jsonText(Object? json) => jsonEncode(json);

Uint8List bytesOf(Object? json) =>
    Uint8List.fromList(utf8.encode(jsonEncode(json)));

const cucutaUrl = 'https://www.cucuta.gov.co/decreto-pico-y-placa';

const franjasCucuta = [
  {'desde': '07:00', 'hasta': '08:30'},
  {'desde': '11:30', 'hasta': '14:30'},
  {'desde': '17:30', 'hasta': '19:30'},
];

const porDiaCucuta = {
  '1': [1, 2],
  '2': [3, 4],
  '3': [5, 6],
  '4': [7, 8],
  '5': [9, 0],
};

Map<String, Object?> ciudadJson({
  String ciudad = 'Cúcuta',
  String municipio = '54001',
  List<String>? municipios,
  List<Map<String, Object?>>? reglas,
}) => {
  'ciudad': ciudad,
  'revisado': '2026-12-09',
  'municipio': municipio,
  'municipios': municipios ?? [municipio],
  'reglas': reglas ?? [diaFijoJson()],
};

Map<String, Object?> diaFijoJson({
  String vehiculo = 'particular',
  String digito = 'ultimo',
  Object? porDia = porDiaCucuta,
  Object? franjas = franjasCucuta,
  Object? vigenteHasta = '2026-12-31',
  bool conDias = true,
}) => {
  'vehiculo': vehiculo,
  'vigenteDesde': '2026-07-01',
  'vigenteHasta': ?vigenteHasta,
  'fuente': {'nombre': 'Decreto 0123 de 2026', 'url': cucutaUrl},
  'horario': {
    if (conDias) 'dias': [1, 2, 3, 4, 5],
    'franjas': franjas,
  },
  'esquema': {
    'tipo': 'dia-fijo',
    'festivos': 'sin-medida',
    'digito': digito,
    'porDia': porDia,
  },
};
