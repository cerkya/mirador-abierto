import type { OtpClient } from '../otp/client.js';
import type { IndiceParaderos } from './indice.js';
import { type PatronOtp, patronesDeParadero, texto } from './salidas.js';

export type Novedad = {
  titulo: string;
  detalle?: string;
  efecto: string;
  rutas: string[];
  desde?: string;
  hasta?: string;
};

export type Novedades = {
  generado: string;
  novedades: Novedad[];
};

type AlertaOtp = {
  id: string;
  alertHeaderText: string | null;
  alertDescriptionText: string | null;
  alertEffect: string | null;
  activityPeriods: { start: string | null; end: string | null }[] | null;
  entities?: ({ route?: { shortName: string | null } | null } | null)[] | null;
};

type Alertas = { alerts: AlertaOtp[] | null } | null;

type HoraConAlertas = {
  stop: { alerts: AlertaOtp[] | null; parentStation: Alertas } | null;
  trip: { route: Alertas } | null;
};

const VENTANA_S = 24 * 60 * 60;
const HORAS_POR_PATRON = 1;
const MAXIMO_NOVEDADES = 10;
const VIGENCIA_MS = 60_000;
const MAXIMO_EN_CACHE = 2000;

const ALERTA =
  'id alertHeaderText(language: "es") alertDescriptionText(language: "es") alertEffect activityPeriods { start end } entities { ... on StopOnRoute { route { shortName } } }';

const patronesConAlertas = patronesDeParadero<HoraConAlertas>(
  `stop { alerts(types: [STOP, STOP_ON_ROUTES]) { ${ALERTA} } parentStation { alerts(types: [STOP]) { ${ALERTA} } } } trip { route { alerts { ${ALERTA} } } }`,
);

type Vigente = { novedad: Novedad; inicio: number | null; id: string };

function iso(valor: string | null): number | null {
  if (valor == null) return null;
  const t = Date.parse(valor);
  return Number.isNaN(t) ? null : t;
}

function periodoVigente(
  alerta: AlertaOtp,
  ahora: number,
): { inicio: number | null; fin: number | null } | null {
  const periodos = alerta.activityPeriods ?? [];
  if (periodos.length === 0) return { inicio: null, fin: null };
  for (const p of periodos) {
    const inicio = iso(p.start);
    const fin = iso(p.end);
    if ((inicio == null || inicio <= ahora) && (fin == null || ahora < fin)) return { inicio, fin };
  }
  return null;
}

function leer(alerta: AlertaOtp, ahora: number): Vigente | null {
  const periodo = periodoVigente(alerta, ahora);
  if (!periodo) return null;
  const encabezado = texto(alerta.alertHeaderText);
  const descripcion = texto(alerta.alertDescriptionText);
  const titulo = encabezado ?? descripcion;
  if (!titulo) return null;
  const detalle = descripcion && descripcion !== titulo ? descripcion : null;
  return {
    id: alerta.id,
    inicio: periodo.inicio,
    novedad: {
      titulo,
      ...(detalle ? { detalle } : {}),
      efecto: texto(alerta.alertEffect) ?? 'UNKNOWN_EFFECT',
      rutas: [],
      ...(periodo.inicio != null ? { desde: new Date(periodo.inicio).toISOString() } : {}),
      ...(periodo.fin != null ? { hasta: new Date(periodo.fin).toISOString() } : {}),
    },
  };
}

function armar(patrones: PatronOtp<HoraConAlertas>[], ahora: number): Novedad[] {
  const porId = new Map<string, Vigente>();
  function sumar(alertas: AlertaOtp[] | null | undefined, ruta: string | null) {
    for (const alerta of alertas ?? []) {
      const actual = porId.get(alerta.id) ?? leer(alerta, ahora);
      if (!actual) continue;
      if (ruta && !actual.novedad.rutas.includes(ruta)) actual.novedad.rutas.push(ruta);
      porId.set(alerta.id, actual);
    }
  }
  const servidas = new Set<string>();
  for (const { pattern } of patrones) {
    const ruta = texto(pattern.route.shortName);
    if (ruta) servidas.add(ruta);
  }
  function sumarDeParada(alertas: AlertaOtp[] | null | undefined) {
    for (const alerta of alertas ?? []) {
      const rutas = (alerta.entities ?? [])
        .map((e) => texto(e?.route?.shortName))
        .filter((r): r is string => r != null && servidas.has(r));
      if (rutas.length === 0) sumar([alerta], null);
      for (const ruta of rutas) sumar([alerta], ruta);
    }
  }
  for (const { pattern, stoptimes } of patrones) {
    const ruta = texto(pattern.route.shortName);
    for (const hora of stoptimes) {
      sumarDeParada(hora.stop?.alerts);
      sumarDeParada(hora.stop?.parentStation?.alerts);
      sumar(hora.trip?.route?.alerts, ruta);
    }
  }
  return [...porId.values()]
    .sort(
      (a, b) =>
        (b.inicio ?? Number.NEGATIVE_INFINITY) - (a.inicio ?? Number.NEGATIVE_INFINITY) ||
        a.id.localeCompare(b.id),
    )
    .slice(0, MAXIMO_NOVEDADES)
    .map(({ novedad }) => ({ ...novedad, rutas: [...novedad.rutas].sort() }));
}

/**
 * Service news at a catalogue stop: the GTFS-RT alerts OpenTripPlanner holds for the stop (a
 * troncal station and its platforms) and for the routes serving it, in force now, in Spanish,
 * once per alert id, newest first, at most 10. The stop resolves exactly as in `/salidas`, through
 * the stop times of the next 24 hours, so a stop with no departures in that window has no news.
 * One answer per stop is shared for 60 s and simultaneous requests share one OTP query; failures
 * are not kept. Answers `null` when the stop is not in the catalogue and rejects when OTP is unset
 * or fails.
 */
export function createNovedades(
  deps: { indice: () => Promise<IndiceParaderos | null>; otp: OtpClient | undefined },
  now: () => Date,
) {
  const cache = new Map<string, { vence: number; novedades: Novedades }>();
  const enCurso = new Map<string, Promise<Novedades | null>>();

  async function consultar(id: string): Promise<Novedades | null> {
    const paradero = (await deps.indice())?.porId.get(id);
    if (!paradero) return null;
    if (!deps.otp) throw new Error('OTP is not configured');
    const ahora = now();
    const patrones = await patronesConAlertas(deps.otp, paradero, {
      desde: Math.floor(ahora.getTime() / 1000),
      rango: VENTANA_S,
      n: HORAS_POR_PATRON,
    });
    const resultado: Novedades = {
      generado: ahora.toISOString(),
      novedades: armar(patrones, ahora.getTime()),
    };
    if (cache.size >= MAXIMO_EN_CACHE) cache.clear();
    cache.set(id, { vence: ahora.getTime() + VIGENCIA_MS, novedades: resultado });
    return resultado;
  }

  return function novedades(id: string): Promise<Novedades | null> {
    const guardado = cache.get(id);
    if (guardado && guardado.vence > now().getTime()) return Promise.resolve(guardado.novedades);
    const actual = enCurso.get(id);
    if (actual) return actual;
    const promesa = consultar(id).finally(() => enCurso.delete(id));
    enCurso.set(id, promesa);
    return promesa;
  };
}
