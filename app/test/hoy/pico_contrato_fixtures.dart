/// Exact copies of mirador's `apps/api/contract/` pico y placa answers (C5a),
/// kept here until `tool/sync_mirador_contract.sh` brings them in.
const contratoMunicipio = r'''{
  "ciudad": "Ciudad de prueba",
  "revisado": "2026-12-09",
  "reglas": [
    {
      "vehiculo": "particular",
      "vigenteDesde": "2026-07-01",
      "vigenteHasta": "2026-12-31",
      "fuente": {
        "nombre": "Decreto de prueba 1 de 2026, artículos 1 y 2",
        "url": "https://example.com/decreto-de-prueba-1-de-2026.pdf"
      },
      "horario": {
        "dias": [
          1,
          2,
          3,
          4,
          5
        ],
        "franjas": [
          {
            "desde": "07:00",
            "hasta": "08:30"
          },
          {
            "desde": "11:30",
            "hasta": "14:30"
          },
          {
            "desde": "17:30",
            "hasta": "19:30"
          }
        ]
      },
      "esquema": {
        "tipo": "dia-fijo",
        "festivos": "sin-medida",
        "digito": "ultimo",
        "porDia": {
          "1": [
            1,
            2
          ],
          "2": [
            3,
            4
          ],
          "3": [
            5,
            6
          ],
          "4": [
            7,
            8
          ],
          "5": [
            9,
            0
          ]
        }
      }
    },
    {
      "vehiculo": "moto",
      "vigenteDesde": "2026-07-01",
      "vigenteHasta": "2026-12-31",
      "fuente": {
        "nombre": "Decreto de prueba 1 de 2026, artículos 1 y 2",
        "url": "https://example.com/decreto-de-prueba-1-de-2026.pdf"
      },
      "horario": {
        "dias": [
          1,
          2,
          3,
          4,
          5,
          6
        ],
        "desde": "05:00",
        "hasta": "20:00"
      },
      "esquema": {
        "tipo": "dia-fijo",
        "festivos": "sin-medida",
        "digito": "primero",
        "porDia": {
          "1": [
            0,
            1
          ],
          "2": [
            2,
            3
          ],
          "3": [
            4,
            5
          ],
          "4": [
            6,
            7
          ],
          "5": [
            8,
            9
          ]
        }
      }
    }
  ],
  "municipio": "00001",
  "municipios": [
    "00001",
    "00002"
  ]
}
''';

const contratoSinDatos = r'''{
  "error": "sin_datos"
}
''';

const contratoBogota = r'''{
  "ciudad": "Bogotá",
  "revisado": "2026-11-30",
  "reglas": [
    {
      "vehiculo": "particular",
      "vigenteDesde": "2025-12-22",
      "fuente": {
        "nombre": "Decreto Distrital 652 de 2025, artículos 226, 227 y 230",
        "url": "https://www.alcaldiabogota.gov.co/sisjur/normas/Norma1.jsp?i=191872"
      },
      "calendario": "https://bogota.gov.co/mi-ciudad/movilidad/pico-y-placa-en-bogota-vehiculos-particulares-1-31-octubre-de-2026",
      "horario": {
        "dias": [
          1,
          2,
          3,
          4,
          5
        ],
        "desde": "06:00",
        "hasta": "21:00"
      },
      "esquema": {
        "tipo": "par-impar",
        "festivos": "sin-medida",
        "restringidosDiaPar": [
          1,
          2,
          3,
          4,
          5
        ],
        "restringidosDiaImpar": [
          6,
          7,
          8,
          9,
          0
        ]
      }
    },
    {
      "vehiculo": "taxi",
      "vigenteDesde": "2025-12-22",
      "fuente": {
        "nombre": "Decreto Distrital 652 de 2025, artículos 260 y 261",
        "url": "https://www.alcaldiabogota.gov.co/sisjur/normas/Norma1.jsp?i=191872"
      },
      "calendario": "https://bogota.gov.co/mi-ciudad/movilidad/movilidad-pico-y-placa-taxis-en-bogota-del-1-al-31-de-octubre-de-2026",
      "horario": {
        "dias": [
          1,
          2,
          3,
          4,
          5,
          6
        ],
        "desde": "05:30",
        "hasta": "21:00"
      },
      "esquema": {
        "tipo": "rotacion",
        "festivos": "sin-medida",
        "pares": [
          [
            1,
            2
          ],
          [
            3,
            4
          ],
          [
            5,
            6
          ],
          [
            7,
            8
          ],
          [
            9,
            0
          ]
        ],
        "diasQueAvanzan": [
          1,
          2,
          3,
          4,
          5,
          6
        ],
        "ancla": {
          "fecha": "2026-10-01",
          "par": [
            5,
            6
          ]
        }
      }
    },
    {
      "vehiculo": "moto",
      "vigenteDesde": "2025-12-22",
      "fuente": {
        "nombre": "Decreto Distrital 652 de 2025, artículo 230, numeral 11",
        "url": "https://www.alcaldiabogota.gov.co/sisjur/normas/Norma1.jsp?i=191872"
      },
      "esquema": {
        "tipo": "exento"
      }
    }
  ],
  "municipio": "11001",
  "municipios": [
    "11001"
  ]
}
''';

const _alcanceCucuta =
    'vehículos matriculados en Cúcuta, Los Patios, Villa del Rosario y El '
    'Zulia, dentro del perímetro de la Diagonal Santander, la Avenida 8, la '
    'Calle 1, la Avenida 10, la Calle 17 y la Avenida Cero';

const fuenteCucutaParticular =
    'Decreto 0212 de 2024 de San José de Cúcuta, artículos tercero, cuarto y '
    'noveno; $_alcanceCucuta';

const _horarioCucuta = {
  'dias': [1, 2, 3, 4, 5],
  'franjas': [
    {'desde': '07:00', 'hasta': '08:30'},
    {'desde': '11:30', 'hasta': '14:30'},
    {'desde': '17:30', 'hasta': '19:30'},
  ],
};

const _esquemaCucuta = {
  'tipo': 'dia-fijo',
  'festivos': 'sin-medida',
  'digito': 'ultimo',
  'porDia': {
    '1': [1, 2],
    '2': [3, 4],
    '3': [5, 6],
    '4': [7, 8],
    '5': [9, 0],
  },
};

const _decretoCucuta =
    'https://cucuta.gov.co/wp-content/uploads/2024/04/DTO.-0212-2024.pdf';

/// The Cúcuta set production serves under `?municipio=54001` (C5a).
const cucutaProduccion = {
  'ciudad': 'Cúcuta',
  'revisado': '2026-12-09',
  'reglas': [
    {
      'vehiculo': 'particular',
      'vigenteDesde': '2024-04-26',
      'fuente': {'nombre': fuenteCucutaParticular, 'url': _decretoCucuta},
      'horario': _horarioCucuta,
      'esquema': _esquemaCucuta,
    },
    {
      'vehiculo': 'moto',
      'vigenteDesde': '2024-04-26',
      'fuente': {
        'nombre':
            'Decreto 0212 de 2024 de San José de Cúcuta, artículos tercero, '
            'cuarto (parágrafo primero) y noveno; $_alcanceCucuta',
        'url': _decretoCucuta,
      },
      'horario': _horarioCucuta,
      'esquema': _esquemaCucuta,
    },
  ],
  'municipio': '54001',
  'municipios': ['54001', '54261', '54405', '54874'],
};
