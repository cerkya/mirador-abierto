import { describe, expect, it } from 'vitest';
import { createOtpClient } from '../otp/client.js';
import { createIndiceParaderos } from '../paraderos/indice.js';
import { createSalidas } from '../paraderos/salidas.js';
import { conFilas, fila } from './paraderos-fakes.js';
import { AHORA, datosEstacion, datosRadio, otpFalso, patron } from './salidas-fakes.js';

const FRAGMENTO = [
  '  fragment Salidas on Stop {',
  '    stoptimesForPatterns(',
  '      startTime: $desde, timeRange: $rango, numberOfDepartures: $n, omitNonPickups: true',
  '    ) {',
  '      pattern { headsign route { shortName color } stops { name } }',
  '      stoptimes { serviceDay scheduledDeparture }',
  '    }',
  '  }',
];

const ESTACION = [
  '',
  '  query Estacion($id: String!, $desde: Long!, $rango: Int!, $n: Int!) {',
  '    station(id: $id) { stops { ...Salidas } }',
  '  }',
  ...FRAGMENTO,
].join('\n');

const RADIO = [
  '',
  '  query Cercanas($lat: Float!, $lon: Float!, $radio: Int!, $desde: Long!, $rango: Int!, $n: Int!) {',
  '    stopsByRadius(lat: $lat, lon: $lon, radius: $radio, first: 6) {',
  '      edges { node { distance stop { gtfsId code ...Salidas } } }',
  '    }',
  '  }',
  ...FRAGMENTO,
].join('\n');

const TRONCAL = fila({
  tipo: 'troncal',
  codigo: '07103',
  nombre: 'Av. Chile',
  direccion: null,
  latitud: 4.66,
  longitud: -74.06,
});

describe('/salidas OTP queries', () => {
  it('sends the station query and then the radius query, byte for byte as before /llegadas', async () => {
    const otp = otpFalso((llamada) =>
      llamada.query.includes('station(')
        ? { body: datosEstacion(null) }
        : {
            body: datosRadio([
              {
                distance: 20,
                code: 'B096',
                patrones: [patron('B28', ['Av. Chile', 'Portal Norte'], ['2026-12-02T15:05:00Z'])],
              },
            ]),
          },
    );
    const salidas = createSalidas(
      {
        indice: createIndiceParaderos(conFilas([TRONCAL])),
        otp: createOtpClient({ baseUrl: 'http://otp.test:8080', fetch: otp.fetch }),
      },
      () => AHORA,
    );

    const respuesta = await salidas('troncal-07103');

    const desde = AHORA.getTime() / 1000;
    expect(otp.llamadas.map((l) => l.query)).toEqual([ESTACION, RADIO]);
    expect(otp.llamadas.map((l) => l.variables)).toEqual([
      { desde, rango: 5400, n: 8, id: 'tm:7103' },
      { desde, rango: 5400, n: 8, lat: 4.66, lon: -74.06, radio: 60 },
    ]);
    expect(respuesta).toEqual({
      fuente: 'horario',
      generado: '2026-12-02T15:00:00.000Z',
      rutas: [{ ruta: 'B28', hacia: 'Portal Norte', salidas: ['2026-12-02T15:05:00.000Z'] }],
    });
  });
});
