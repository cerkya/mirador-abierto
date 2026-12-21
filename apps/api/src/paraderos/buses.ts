import type { OtpClient } from '../otp/client.js';
import type { IndiceParaderos } from './indice.js';
import { type PatronOtp, patronesDeParadero, texto } from './salidas.js';

export type Bus = { lat: number; lon: number; paradas?: number; actualizado: string };

export type Buses = { generado: string; buses: Bus[] };

type VehiculoOtp = {
  lat: number | null;
  lon: number | null;
  lastUpdate: string | null;
  stopRelationship: { status: string; stop: { gtfsId: string } | null } | null;
};

type HoraConBuses = {
  stopPositionInPattern: number;
  trip: {
    pattern: {
      code: string;
      stops: { gtfsId: string }[] | null;
      vehiclePositions: VehiculoOtp[] | null;
    } | null;
  } | null;
};

type PorRuta = { generado: string; rutas: Map<string, Bus[]> };

const VENTANA_S = 3 * 60 * 60;
const HORAS_POR_PATRON = 1;
const VIGENCIA_MS = 20_000;
const MAXIMO_EN_CACHE = 2000;

const patronesConBuses = patronesDeParadero<HoraConBuses>(
  'stopPositionInPattern trip { pattern { code stops { gtfsId } vehiclePositions { lat lon lastUpdate stopRelationship { status stop { gtfsId } } } } }',
);

function leer(
  vehiculo: VehiculoOtp,
  paradas: string[],
  aqui: number,
): (Bus & { orden: number }) | null {
  const { lat, lon } = vehiculo;
  if (lat == null || lon == null) return null;
  const instante = vehiculo.lastUpdate == null ? Number.NaN : Date.parse(vehiculo.lastUpdate);
  if (Number.isNaN(instante)) return null;
  const actualizado = new Date(instante).toISOString();
  const proxima = vehiculo.stopRelationship?.stop?.gtfsId;
  const donde = proxima == null ? -1 : paradas.indexOf(proxima);
  if (donde < 0) return { lat, lon, actualizado, orden: Number.POSITIVE_INFINITY };
  const faltan = aqui - donde;
  if (faltan < 0) return null;
  return { lat, lon, paradas: faltan, actualizado, orden: faltan };
}

function armar(patrones: PatronOtp<HoraConBuses>[]): Map<string, Bus[]> {
  const vistos = new Set<string>();
  const porRuta = new Map<string, (Bus & { orden: number })[]>();
  for (const { pattern, stoptimes } of patrones) {
    const ruta = texto(pattern.route.shortName);
    if (!ruta) continue;
    for (const hora of stoptimes) {
      const patron = hora.trip?.pattern;
      if (!patron) continue;
      if (vistos.has(patron.code)) continue;
      vistos.add(patron.code);
      const paradas = (patron.stops ?? []).map((s) => s.gtfsId);
      const lista = porRuta.get(ruta) ?? [];
      for (const vehiculo of patron.vehiclePositions ?? []) {
        const bus = leer(vehiculo, paradas, hora.stopPositionInPattern);
        if (bus) lista.push(bus);
      }
      porRuta.set(ruta, lista);
    }
  }
  return new Map(
    [...porRuta].map(([ruta, lista]) => [
      ruta,
      lista
        .sort((a, b) => a.orden - b.orden || 0)
        .map(({ lat, lon, paradas, actualizado }) => ({
          lat,
          lon,
          ...(paradas === undefined ? {} : { paradas }),
          actualizado,
        })),
    ]),
  );
}

/**
 * Where a route's buses heading to a catalogue stop are now, from the GTFS-RT vehicle positions
 * OpenTripPlanner keeps on the patterns serving the stop (resolved as in `/salidas`). A bus past
 * the stop is dropped; `paradas` counts the stops from the one the bus is at or heading to up to
 * this stop (0: heading to or at it) and is left out when that stop is unknown. Answers carry no
 * vehicle, label, plate or trip id. One OTP answer per stop is shared by every route for 20 s and
 * simultaneous requests share one query; failures are not kept. Answers `null` when the stop is
 * not in the catalogue and rejects when OTP is unset or fails.
 */
export function createBuses(
  deps: { indice: () => Promise<IndiceParaderos | null>; otp: OtpClient | undefined },
  now: () => Date,
) {
  const cache = new Map<string, { vence: number; porRuta: PorRuta }>();
  const enCurso = new Map<string, Promise<PorRuta | null>>();

  async function consultar(id: string): Promise<PorRuta | null> {
    const paradero = (await deps.indice())?.porId.get(id);
    if (!paradero) return null;
    if (!deps.otp) throw new Error('OTP is not configured');
    const ahora = now();
    const patrones = await patronesConBuses(deps.otp, paradero, {
      desde: Math.floor(ahora.getTime() / 1000),
      rango: VENTANA_S,
      n: HORAS_POR_PATRON,
    });
    const resultado: PorRuta = { generado: ahora.toISOString(), rutas: armar(patrones) };
    if (cache.size >= MAXIMO_EN_CACHE) cache.clear();
    cache.set(id, { vence: ahora.getTime() + VIGENCIA_MS, porRuta: resultado });
    return resultado;
  }

  function porParadero(id: string): Promise<PorRuta | null> {
    const guardado = cache.get(id);
    if (guardado && guardado.vence > now().getTime()) return Promise.resolve(guardado.porRuta);
    const actual = enCurso.get(id);
    if (actual) return actual;
    const promesa = consultar(id).finally(() => enCurso.delete(id));
    enCurso.set(id, promesa);
    return promesa;
  }

  return async function buses(id: string, ruta: string): Promise<Buses | null> {
    const porRuta = await porParadero(id);
    if (!porRuta) return null;
    return { generado: porRuta.generado, buses: porRuta.rutas.get(ruta) ?? [] };
  };
}
