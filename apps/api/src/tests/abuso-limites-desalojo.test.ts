import { describe, expect, it } from 'vitest';
import { limiteFallos } from '../llaves/anonimos.js';

const MINUTO = Date.parse('2026-12-21T13:00:00Z');
const ahora = () => MINUTO + 15_000;
const turno = () => new Promise<void>((listo) => setImmediate(listo));
const dormir = (ms: number) => new Promise<void>((listo) => setTimeout(listo, ms));

function azar(semilla: number) {
  let s = semilla >>> 0;
  return () => {
    s = (s + 0x6d2b79f5) >>> 0;
    let t = s;
    t = Math.imul(t ^ (t >>> 15), t | 1);
    t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

describe('in-flight lookup table under load (finding 6)', () => {
  it('is empty after 11 simultaneous keys from each of 500 clients fail on separate turns', async () => {
    const fallos = limiteFallos(10, 1_000);
    for (let i = 0; i < 500; i++) {
      const ip = `198.18.${i >> 8}.${i & 255}`;
      const reservas = Array.from({ length: 11 }, () => fallos.reservar(ip, ahora));
      for (let k = 0; k < 10; k++) {
        await turno();
        fallos.soltar(ip, ahora(), true);
      }
      expect((await Promise.all(reservas)).sort((a, b) => a - b)).toEqual([
        ...Array(10).fill(0),
        45_000,
      ]);
      expect(fallos.clientesEnVuelo()).toBe(0);
    }
  });

  it('wakes the waiter of the client it drops, stays at maxClientes and empties once every lookup ends', async () => {
    const fallos = limiteFallos(10, 1_000, 2);
    const [a, b, c] = ['203.0.113.90', '203.0.113.91', '203.0.113.92'] as const;
    await Promise.all(Array.from({ length: 10 }, () => fallos.reservar(a, ahora)));
    let respuesta: number | undefined;
    const espera = fallos.reservar(a, ahora).then((ms) => {
      respuesta = ms;
    });
    expect(await fallos.reservar(b, ahora)).toBe(0);
    await turno();
    expect(respuesta).toBeUndefined();
    expect(fallos.clientesEnVuelo()).toBe(2);

    expect(await fallos.reservar(c, ahora)).toBe(0);
    await turno();
    expect(respuesta).toBeDefined();
    expect(fallos.clientesEnVuelo()).toBe(2);

    await espera;
    for (let i = 0; i < 11; i++) fallos.soltar(a, ahora(), false);
    fallos.soltar(b, ahora(), false);
    fallos.soltar(c, ahora(), false);
    expect(fallos.clientesEnVuelo()).toBe(0);

    const otraVez = await Promise.all(Array.from({ length: 10 }, () => fallos.reservar(a, ahora)));
    expect(otraVez).toEqual(Array(10).fill(0));
    for (let i = 0; i < 10; i++) fallos.soltar(a, ahora(), false);
    expect(fallos.clientesEnVuelo()).toBe(0);
  });

  it('never holds more than maxClientes clients nor keeps one after random reservations, releases and waits', async () => {
    for (const semilla of [1, 2, 3, 4]) {
      const rnd = azar(semilla);
      const maxClientes = 1 + Math.floor(rnd() * 3);
      const fallos = limiteFallos(4, 15, maxClientes);
      const pendientes = new Set<Promise<void>>();
      const concedidas: string[] = [];
      let reloj = ahora();
      for (let paso = 0; paso < 800; paso++) {
        const x = rnd();
        if (x < 0.5) {
          const ip = `198.51.100.${1 + Math.floor(rnd() * 5)}`;
          const reserva: Promise<void> = fallos
            .reservar(ip, () => reloj)
            .then((ms) => {
              if (ms === 0) concedidas.push(ip);
              pendientes.delete(reserva);
            });
          pendientes.add(reserva);
        } else if (x < 0.9) {
          const [ip] = concedidas.splice(Math.floor(rnd() * concedidas.length), 1);
          if (ip !== undefined) fallos.soltar(ip, reloj, rnd() < 0.3);
        } else if (x < 0.99) {
          await turno();
        } else {
          reloj += 60_000;
        }
        expect(fallos.clientesEnVuelo()).toBeLessThanOrEqual(maxClientes);
      }
      for (let ronda = 0; ronda < 400 && pendientes.size + concedidas.length > 0; ronda++) {
        for (const ip of concedidas.splice(0)) fallos.soltar(ip, reloj, false);
        await dormir(5);
      }
      expect(pendientes.size).toBe(0);
      expect(fallos.clientesEnVuelo()).toBe(0);
    }
  });
});
