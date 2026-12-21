import type { OtpClient } from '../otp/client.js';
import { codigoDe, type IndiceParaderos, idEstacionOtp } from './indice.js';
import type { Paradero } from './types.js';

export type RutaSalidas = {
  ruta: string;
  color?: string;
  hacia: string;
  salidas: string[];
};

export type Salidas = {
  fuente: 'horario';
  generado: string;
  rutas: RutaSalidas[];
};

/** One OTP pattern at a stop with the stop times selected by the caller. */
export type PatronOtp<S> = {
  pattern: {
    headsign: string | null;
    route: { shortName: string | null; color: string | null };
    stops: { name: string | null }[] | null;
  };
  stoptimes: S[];
};

type Patron = PatronOtp<{ serviceDay: number; scheduledDeparture: number }>;

type ParadaOtp<S> = { stoptimesForPatterns: PatronOtp<S>[] };

const VENTANA_S = 90 * 60;
const SALIDAS_POR_PATRON = 8;
/** Radius around a catalogue stop within which its GTFS counterpart is searched. */
export const RADIO_M = 60;
const VIGENCIA_MS = 60_000;
const MAXIMO_EN_CACHE = 2000;

function fragmento(campos: string): string {
  return `
  fragment Salidas on Stop {
    stoptimesForPatterns(
      startTime: $desde, timeRange: $rango, numberOfDepartures: $n, omitNonPickups: true
    ) {
      pattern { headsign route { shortName color } stops { name } }
      stoptimes { ${campos} }
    }
  }`;
}

function estacion(campos: string): string {
  return `
  query Estacion($id: String!, $desde: Long!, $rango: Int!, $n: Int!) {
    station(id: $id) { stops { ...Salidas } }
  }${fragmento(campos)}`;
}

function radio(campos: string): string {
  return `
  query Cercanas($lat: Float!, $lon: Float!, $radio: Int!, $desde: Long!, $rango: Int!, $n: Int!) {
    stopsByRadius(lat: $lat, lon: $lon, radius: $radio, first: 6) {
      edges { node { distance stop { gtfsId code ...Salidas } } }
    }
  }${fragmento(campos)}`;
}

/** Window and per-pattern limit of an OTP stop-time query, starting at `desde` (Unix seconds). */
export type VentanaOtp = { desde: number; rango: number; n: number };

/**
 * Builds the stop resolution `/salidas` and `/llegadas` share. Troncal ids (`07103`) match the
 * GTFS station id without leading zeros and read every child stop; zonal ids (`005A13`) match the
 * GTFS `stop_code` with a `_TM` suffix; anything else, or a station OTP does not know, falls back
 * to the nearest GTFS stop within 60 m. `campos` selects the `Stoptime` fields of each stop time.
 */
export function patronesDeParadero<S>(campos: string) {
  const consultaEstacion = estacion(campos);
  const consultaRadio = radio(campos);

  async function porRadio(
    otp: OtpClient,
    paradero: Paradero,
    ventana: VentanaOtp,
  ): Promise<PatronOtp<S>[]> {
    const datos = await otp.consultar<{
      stopsByRadius: {
        edges: {
          node: {
            distance: number | null;
            stop: { code: string | null } & ParadaOtp<S>;
          };
        }[];
      };
    }>(consultaRadio, { ...ventana, lat: paradero.lat, lon: paradero.lon, radio: RADIO_M });
    const cercanas = datos.stopsByRadius.edges.map((e) => e.node);
    const esperado = `${codigoDe(paradero)}_TM`;
    const elegida =
      cercanas.find((c) => c.stop.code === esperado) ??
      [...cercanas].sort((a, b) => (a.distance ?? 0) - (b.distance ?? 0))[0];
    return elegida?.stop.stoptimesForPatterns ?? [];
  }

  return async function patrones(
    otp: OtpClient,
    paradero: Paradero,
    ventana: VentanaOtp,
  ): Promise<PatronOtp<S>[]> {
    if (paradero.tipo === 'troncal') {
      const datos = await otp.consultar<{ station: { stops: ParadaOtp<S>[] | null } | null }>(
        consultaEstacion,
        { ...ventana, id: idEstacionOtp(paradero) },
      );
      const hijas = datos.station?.stops;
      if (hijas?.length) return hijas.flatMap((h) => h.stoptimesForPatterns);
    }
    return porRadio(otp, paradero, ventana);
  };
}

const patronesSalidas = patronesDeParadero<Patron['stoptimes'][number]>(
  'serviceDay scheduledDeparture',
);

/** Collapses whitespace; empty or missing text is `null`. */
export function texto(valor: string | null | undefined): string | null {
  const limpio = valor?.replace(/\s+/g, ' ').trim();
  return limpio ? limpio : null;
}

/** Where a pattern goes: its headsign, else the name of its last stop. */
export function destino(patron: {
  headsign: string | null;
  stops: { name: string | null }[] | null;
}): string | null {
  const paradas = patron.stops ?? [];
  return texto(patron.headsign) ?? texto(paradas[paradas.length - 1]?.name);
}

function agrupar(patrones: Patron[], desde: number, hasta: number): RutaSalidas[] {
  const grupos = new Map<string, RutaSalidas>();
  for (const { pattern, stoptimes } of patrones) {
    const ruta = texto(pattern.route.shortName);
    const hacia = destino(pattern);
    if (!ruta || !hacia) continue;
    const instantes = stoptimes
      .map((s) => s.serviceDay + s.scheduledDeparture)
      .filter((t) => t >= desde && t <= hasta);
    if (instantes.length === 0) continue;
    const clave = `${ruta}\u0000${hacia}`;
    const color = texto(pattern.route.color);
    const grupo = grupos.get(clave) ?? {
      ruta,
      ...(color ? { color } : {}),
      hacia,
      salidas: [],
    };
    grupo.salidas.push(...instantes.map((t) => new Date(t * 1000).toISOString()));
    grupos.set(clave, grupo);
  }
  return [...grupos.values()]
    .map((g) => ({ ...g, salidas: [...new Set(g.salidas)].sort() }))
    .sort(
      (a, b) =>
        (a.salidas[0] ?? '').localeCompare(b.salidas[0] ?? '') || a.ruta.localeCompare(b.ruta),
    );
}

/**
 * Lists the next 90 minutes of scheduled departures per route at a catalogue stop, resolved to
 * OpenTripPlanner by {@link patronesDeParadero}.
 */
export function createSalidas(
  deps: { indice: () => Promise<IndiceParaderos | null>; otp: OtpClient | undefined },
  now: () => Date,
) {
  const cache = new Map<string, { vence: number; salidas: Salidas }>();

  async function buscar(id: string): Promise<Paradero | null> {
    return (await deps.indice())?.porId.get(id) ?? null;
  }

  return async function salidas(id: string): Promise<Salidas | null> {
    const ahora = now();
    const guardado = cache.get(id);
    if (guardado && guardado.vence > ahora.getTime()) return guardado.salidas;
    const paradero = await buscar(id);
    if (!paradero) return null;
    if (!deps.otp) throw new Error('OTP is not configured');
    const desde = Math.floor(ahora.getTime() / 1000);
    const base = { desde, rango: VENTANA_S, n: SALIDAS_POR_PATRON };
    const resultado: Salidas = {
      fuente: 'horario',
      generado: ahora.toISOString(),
      rutas: agrupar(await patronesSalidas(deps.otp, paradero, base), desde, desde + VENTANA_S),
    };
    if (cache.size >= MAXIMO_EN_CACHE) cache.clear();
    cache.set(id, { vence: ahora.getTime() + VIGENCIA_MS, salidas: resultado });
    return resultado;
  };
}
