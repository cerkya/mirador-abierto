import type { OtpClient } from '../otp/client.js';
import type { IndiceParaderos } from './indice.js';
import { destino, type PatronOtp, patronesDeParadero, texto } from './salidas.js';

export type Llegada = { ruta: string; hacia: string; minutos: number; llega: string };

export type Llegadas = {
  fuente: 'en_vivo';
  generado: string;
  llegadas: Llegada[];
};

type HoraVivo = { serviceDay: number; realtime: boolean | null; realtimeArrival: number | null };

const VENTANA_S = 90 * 60;
const HORAS_POR_PATRON = 10;
const MAXIMO_LLEGADAS = 10;
const VIGENCIA_MS = 20_000;
const MAXIMO_EN_CACHE = 2000;

const patronesVivos = patronesDeParadero<HoraVivo>('serviceDay realtime realtimeArrival');

function armar(patrones: PatronOtp<HoraVivo>[], desde: number, hasta: number): Llegada[] {
  const vistas = new Set<string>();
  const llegadas: (Llegada & { instante: number })[] = [];
  for (const { pattern, stoptimes } of patrones) {
    const ruta = texto(pattern.route.shortName);
    const hacia = destino(pattern);
    if (!ruta || !hacia) continue;
    for (const hora of stoptimes) {
      if (hora.realtime !== true || hora.realtimeArrival == null) continue;
      const instante = hora.serviceDay + hora.realtimeArrival;
      if (instante < desde || instante > hasta) continue;
      const llega = new Date(instante * 1000).toISOString();
      const clave = `${ruta}\u0000${hacia}\u0000${llega}`;
      if (vistas.has(clave)) continue;
      vistas.add(clave);
      const minutos = Math.max(0, Math.round((instante - desde) / 60));
      llegadas.push({ ruta, hacia, minutos, llega, instante });
    }
  }
  return llegadas
    .sort((a, b) => a.instante - b.instante || a.ruta.localeCompare(b.ruta))
    .slice(0, MAXIMO_LLEGADAS)
    .map(({ ruta, hacia, minutos, llega }) => ({ ruta, hacia, minutos, llega }));
}

/**
 * Live arrivals at a catalogue stop: the stop times OpenTripPlanner marks as real time (from the
 * TransMilenio GTFS-RT trip updates) in the next 90 minutes, sorted by arrival, at most 10. The
 * stop resolves exactly as in `/salidas`. One answer per stop is shared for 20 s and simultaneous
 * requests share one OTP query; failures are not kept. Answers `null` when the stop is not in the
 * catalogue and rejects when OTP is unset or fails.
 */
export function createLlegadas(
  deps: { indice: () => Promise<IndiceParaderos | null>; otp: OtpClient | undefined },
  now: () => Date,
) {
  const cache = new Map<string, { vence: number; llegadas: Llegadas }>();
  const enCurso = new Map<string, Promise<Llegadas | null>>();

  async function consultar(id: string): Promise<Llegadas | null> {
    const paradero = (await deps.indice())?.porId.get(id);
    if (!paradero) return null;
    if (!deps.otp) throw new Error('OTP is not configured');
    const ahora = now();
    const desde = Math.floor(ahora.getTime() / 1000);
    const patrones = await patronesVivos(deps.otp, paradero, {
      desde,
      rango: VENTANA_S,
      n: HORAS_POR_PATRON,
    });
    const resultado: Llegadas = {
      fuente: 'en_vivo',
      generado: ahora.toISOString(),
      llegadas: armar(patrones, desde, desde + VENTANA_S),
    };
    if (cache.size >= MAXIMO_EN_CACHE) cache.clear();
    cache.set(id, { vence: ahora.getTime() + VIGENCIA_MS, llegadas: resultado });
    return resultado;
  }

  return function llegadas(id: string): Promise<Llegadas | null> {
    const guardado = cache.get(id);
    if (guardado && guardado.vence > now().getTime()) return Promise.resolve(guardado.llegadas);
    const actual = enCurso.get(id);
    if (actual) return actual;
    const promesa = consultar(id).finally(() => enCurso.delete(id));
    enCurso.set(id, promesa);
    return promesa;
  };
}
