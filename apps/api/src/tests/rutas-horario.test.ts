import { describe, expect, it } from 'vitest';
import { createApp } from '../app.js';
import { createOtpClient } from '../otp/client.js';
import { sinActivas } from './activas-fakes.js';
import { sinAire } from './aire-fakes.js';
import { sinClinicas } from './clinicas-fakes.js';
import { sinEmpresas } from './empresas-fakes.js';
import { sinMedicamentos } from './medicamentos-fakes.js';
import { sinObras } from './obras-fakes.js';
import { conFilas, fila } from './paraderos-fakes.js';
import { sinPlata } from './plata-fakes.js';
import { sinPrecios } from './precios-fakes.js';
import { bogota, bus, datosPlan, itinerario, plataforma, responderOtp } from './rutas-fakes.js';
import { AHORA, otpFalso } from './salidas-fakes.js';
import { sinWifi } from './wifi-fakes.js';

describe('GET /v1/rutas with the OTP real-time updaters on', () => {
  it('plans on the timetable: asks OTP to leave real-time updates out', async () => {
    const tramo = bus(
      'B13',
      plataforma('7103', 'Av. Chile'),
      plataforma('2000', 'Portal Norte', 'T2A'),
      bogota('10:05'),
      bogota('10:30'),
    );
    const otp = otpFalso(responderOtp({ plan: { body: datosPlan([itinerario([tramo])]) } }));
    const app = createApp({
      version: 't',
      checkDb: async () => true,
      latestRuns: async () => new Map(),
      aire: sinAire,
      clinicas: sinClinicas,
      empresas: sinEmpresas,
      medicamentos: sinMedicamentos,
      obras: sinObras,
      paraderos: conFilas([
        fila({
          tipo: 'troncal',
          codigo: '07103',
          nombre: 'Av. Chile',
          latitud: 4.66,
          longitud: -74.06,
        }),
        fila({
          tipo: 'troncal',
          codigo: '02000',
          nombre: 'Portal Norte',
          latitud: 4.75,
          longitud: -74.04,
        }),
      ]),
      plata: sinPlata,
      precios: sinPrecios,
      wifi: sinWifi,
      activas: sinActivas,
      otp: createOtpClient({ baseUrl: 'http://otp.test:8080', fetch: otp.fetch }),
      now: () => AHORA,
    });

    const res = await app.request('/v1/rutas?desde=troncal-07103&hasta=troncal-02000');

    expect(res.status).toBe(200);
    expect((await res.json()).fuente).toBe('horario');
    const plan = otp.llamadas.find((l) => l.query.includes('planConnection'));
    expect(plan?.query).toMatch(/timetable:\s*\{\s*excludeRealTimeUpdates:\s*true\s*\}/);
  });
});
