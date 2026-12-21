import type { OtpClient } from '../otp/client.js';
import { codigoDe, type IndiceParaderos, idEstacionOtp } from '../paraderos/indice.js';
import { destino, RADIO_M, texto } from '../paraderos/salidas.js';
import type { Paradero } from '../paraderos/types.js';

export type LugarRuta = { id?: string; nombre: string };

export type TramoCaminar = { tipo: 'caminar'; minutos: number; metros: number; hasta: LugarRuta };

export type Servicio = 'troncal' | 'zonal' | 'alimentador';

export type TramoBus = {
  tipo: 'bus';
  ruta: string;
  servicio?: Servicio;
  hacia?: string;
  sube: LugarRuta & { hora: string };
  baja: LugarRuta & { hora: string };
  paradas: number;
};

export type OpcionRuta = {
  sale: string;
  llega: string;
  transbordos: number;
  caminata: number;
  tramos: (TramoCaminar | TramoBus)[];
};

export type Motivo = 'sin_ruta' | 'sin_servicio' | 'a_pie' | 'fuera_de_cobertura';

export type Rutas = {
  fuente: 'horario';
  generado: string;
  opciones: OpcionRuta[];
  motivo?: Motivo;
};

type ParadaOtp = {
  gtfsId: string;
  code: string | null;
  name: string | null;
  parentStation: { gtfsId: string; name: string | null } | null;
};

type LugarOtp = { name: string | null; stop: ParadaOtp | null };

type TramoOtp = {
  transitLeg: boolean | null;
  distance: number | null;
  duration: number | null;
  headsign: string | null;
  start: { scheduledTime: string };
  end: { scheduledTime: string };
  from: LugarOtp;
  to: LugarOtp;
  route: { shortName: string | null; longName: string | null; color: string | null } | null;
  trip: {
    pattern: {
      stops: { name: string | null; parentStation: { name: string | null } | null }[] | null;
    } | null;
  } | null;
  stopCalls: unknown[];
};

type ItinerarioOtp = {
  start: string | null;
  end: string | null;
  numberOfTransfers: number;
  legs: (TramoOtp | null)[];
};

type PlanOtp = {
  planConnection: {
    routingErrors: { code: string }[];
    edges: ({ node: ItinerarioOtp } | null)[] | null;
  } | null;
};

type UbicacionOtp =
  | { stopLocation: { stopLocationId: string } }
  | { coordinate: { latitude: number; longitude: number } };

const MAXIMO_OPCIONES = 12;
const TIMEOUT_PLAN_MS = 8000;
const VIGENCIA_MS = 30_000;
const MAXIMO_EN_CACHE = 2000;
export const MAXIMO_PLANES = 3;
export const REINTENTO_RUTAS_S = 5;

export class RutasOcupadas extends Error {
  readonly segundos = REINTENTO_RUTAS_S;

  constructor() {
    super('route planning is at its limit');
  }
}

const SERVICIOS: Record<string, Servicio> = {
  ff0000: 'troncal',
  '0000ff': 'zonal',
  '00ff00': 'alimentador',
};

const MOTIVOS: [Motivo, string[]][] = [
  ['fuera_de_cobertura', ['LOCATION_NOT_FOUND', 'NO_STOPS_IN_RANGE', 'OUTSIDE_BOUNDS']],
  ['a_pie', ['WALKING_BETTER_THAN_TRANSIT']],
  ['sin_servicio', ['NO_TRANSIT_CONNECTION_IN_SEARCH_WINDOW']],
];

const PARADA = 'gtfsId code name parentStation { gtfsId name }';

const PLAN = `
  query Plan($origen: PlanLabeledLocationInput!, $destino: PlanLabeledLocationInput!, $sale: OffsetDateTime!, $n: Int!) {
    planConnection(origin: $origen, destination: $destino, dateTime: { earliestDeparture: $sale }, first: $n, preferences: { transit: { timetable: { excludeRealTimeUpdates: true } } }) {
      routingErrors { code }
      edges {
        node {
          start end numberOfTransfers
          legs {
            transitLeg distance duration headsign
            start { scheduledTime } end { scheduledTime }
            from { name stop { ${PARADA} } }
            to { name stop { ${PARADA} } }
            route { shortName longName color }
            trip { pattern { stops { name parentStation { name } } } }
            stopCalls { stopLocation { __typename } }
          }
        }
      }
    }
  }`;

const ESTACION = `
  query EstacionRuta($id: String!) { station(id: $id) { gtfsId stops { gtfsId } } }`;

const CERCANAS = `
  query CercanasRuta($lat: Float!, $lon: Float!, $radio: Int!) {
    stopsByRadius(lat: $lat, lon: $lon, radius: $radio, first: 10) {
      edges { node { stop { gtfsId code } } }
    }
  }`;

function iso(valor: string): string {
  return new Date(valor).toISOString();
}

function minutos(segundos: number | null): number {
  return Math.ceil((segundos ?? 0) / 60);
}

function catalogoDe(indice: IndiceParaderos, parada: ParadaOtp | null): Paradero | null {
  if (!parada) return null;
  const estacion = parada.parentStation?.gtfsId.match(/^tm:(.+)$/)?.[1];
  const codigo = parada.code?.match(/^(.+)_TM$/)?.[1];
  return (
    (estacion ? indice.troncalPorEstacion.get(estacion) : undefined) ??
    (codigo ? indice.porId.get(`zonal-${codigo}`) : undefined) ??
    null
  );
}

function lugarDe(indice: IndiceParaderos, lugar: LugarOtp): LugarRuta {
  const paradero = catalogoDe(indice, lugar.stop);
  if (paradero) return { id: paradero.id, nombre: paradero.nombre };
  const parada = lugar.stop;
  return {
    nombre: texto(parada?.parentStation?.name) ?? texto(parada?.name) ?? texto(lugar.name) ?? '',
  };
}

function tramoBus(indice: IndiceParaderos, tramo: TramoOtp): TramoBus {
  const ruta = texto(tramo.route?.shortName) ?? texto(tramo.route?.longName) ?? '';
  const servicio = SERVICIOS[texto(tramo.route?.color)?.toLowerCase() ?? ''];
  const hacia = destino({
    headsign: texto(tramo.headsign) === ruta ? null : tramo.headsign,
    stops:
      tramo.trip?.pattern?.stops?.map((s) => ({ name: s.parentStation?.name ?? s.name })) ?? null,
  });
  return {
    tipo: 'bus',
    ruta,
    ...(servicio ? { servicio } : {}),
    ...(hacia ? { hacia } : {}),
    sube: { ...lugarDe(indice, tramo.from), hora: iso(tramo.start.scheduledTime) },
    baja: { ...lugarDe(indice, tramo.to), hora: iso(tramo.end.scheduledTime) },
    paradas: Math.max(tramo.stopCalls.length - 1, 0),
  };
}

function opcionDe(
  indice: IndiceParaderos,
  itinerario: ItinerarioOtp,
  hasta: Paradero,
): OpcionRuta | null {
  const legs = itinerario.legs.filter((l): l is TramoOtp => l !== null);
  const primero = legs[0];
  const ultimo = legs[legs.length - 1];
  if (!primero || !ultimo) return null;
  const tramos = legs.flatMap((tramo, i): (TramoCaminar | TramoBus)[] => {
    if (tramo.transitLeg) return [tramoBus(indice, tramo)];
    const caminata: TramoCaminar = {
      tipo: 'caminar',
      minutos: minutos(tramo.duration),
      metros: Math.round(tramo.distance ?? 0),
      hasta:
        i === legs.length - 1 ? { id: hasta.id, nombre: hasta.nombre } : lugarDe(indice, tramo.to),
    };
    return caminata.minutos === 0 && caminata.metros === 0 ? [] : [caminata];
  });
  return {
    sale: iso(itinerario.start ?? primero.start.scheduledTime),
    llega: iso(itinerario.end ?? ultimo.end.scheduledTime),
    transbordos: itinerario.numberOfTransfers,
    caminata: tramos.reduce((suma, t) => suma + (t.tipo === 'caminar' ? t.minutos : 0), 0),
    tramos,
  };
}

function motivoDe(codigos: string[]): Motivo {
  if (codigos.includes('OUTSIDE_SERVICE_PERIOD'))
    throw new Error('OTP has no service for this date');
  const encontrado = MOTIVOS.find(([, posibles]) => posibles.some((c) => codigos.includes(c)));
  return encontrado?.[0] ?? 'sin_ruta';
}

/**
 * Plans a trip between two catalogue stops with OpenTripPlanner's `planConnection`, leaving now,
 * and answers up to 12 scheduled options sorted by arrival. A troncal stop is sent as its GTFS
 * station (`tm:<num_est>`), a zonal stop as the GTFS stop within 60 m whose code is
 * `<cenefa>_TM`; either falls back to the catalogue coordinates. Answers `null` when a stop is not
 * in the catalogue, without asking OTP, and rejects when OTP is unset, fails or has no service.
 * Identical requests in the same 30-second bucket share one plan, and at most `MAXIMO_PLANES`
 * plans run at once; beyond that it rejects with `RutasOcupadas` without asking OTP.
 */
export function createRutas(
  deps: { indice: () => Promise<IndiceParaderos | null>; otp: OtpClient | undefined },
  now: () => Date,
) {
  let resoluciones: { version: number; porId: Map<string, UbicacionOtp> } | null = null;
  const cache = new Map<string, { vence: number; rutas: Rutas }>();
  const enCurso = new Map<string, Promise<Rutas>>();
  let planeando = 0;

  async function resolver(otp: OtpClient, paradero: Paradero): Promise<UbicacionOtp> {
    if (paradero.tipo === 'troncal') {
      const datos = await otp.consultar<{
        station: { gtfsId: string; stops: { gtfsId: string }[] | null } | null;
      }>(ESTACION, { id: idEstacionOtp(paradero) });
      if (datos.station?.stops?.length)
        return { stopLocation: { stopLocationId: datos.station.gtfsId } };
    } else {
      const datos = await otp.consultar<{
        stopsByRadius: { edges: { node: { stop: { gtfsId: string; code: string | null } } }[] };
      }>(CERCANAS, { lat: paradero.lat, lon: paradero.lon, radio: RADIO_M });
      const esperado = `${codigoDe(paradero)}_TM`;
      const parada = datos.stopsByRadius.edges.find((e) => e.node.stop.code === esperado);
      if (parada) return { stopLocation: { stopLocationId: parada.node.stop.gtfsId } };
    }
    return { coordinate: { latitude: paradero.lat, longitude: paradero.lon } };
  }

  async function ubicacion(
    otp: OtpClient,
    indice: IndiceParaderos,
    paradero: Paradero,
  ): Promise<UbicacionOtp> {
    if (resoluciones?.version !== indice.version)
      resoluciones = { version: indice.version, porId: new Map() };
    const guardada = resoluciones.porId.get(paradero.id);
    if (guardada) return guardada;
    const nueva = await resolver(otp, paradero);
    resoluciones.porId.set(paradero.id, nueva);
    return nueva;
  }

  async function planear(
    otp: OtpClient,
    indice: IndiceParaderos,
    desde: Paradero,
    hasta: Paradero,
    ahora: Date,
    clave: string,
  ): Promise<Rutas> {
    const [origen, destinoPlan] = await Promise.all([
      ubicacion(otp, indice, desde),
      ubicacion(otp, indice, hasta),
    ]);
    const datos = await otp.consultar<PlanOtp>(
      PLAN,
      {
        origen: { location: origen },
        destino: { location: destinoPlan },
        sale: ahora.toISOString(),
        n: MAXIMO_OPCIONES,
      },
      { timeoutMs: TIMEOUT_PLAN_MS },
    );
    const plan = datos.planConnection;
    if (!plan) throw new Error('OTP answered without a plan');
    const opciones = (plan.edges ?? [])
      .map((e) => (e ? opcionDe(indice, e.node, hasta) : null))
      .filter((o): o is OpcionRuta => o !== null)
      .sort((a, b) => a.llega.localeCompare(b.llega) || a.sale.localeCompare(b.sale))
      .slice(0, MAXIMO_OPCIONES);
    const resultado: Rutas = {
      fuente: 'horario',
      generado: ahora.toISOString(),
      opciones,
      ...(opciones.length === 0 ? { motivo: motivoDe(plan.routingErrors.map((e) => e.code)) } : {}),
    };
    if (cache.size >= MAXIMO_EN_CACHE) cache.clear();
    cache.set(clave, { vence: ahora.getTime() + VIGENCIA_MS, rutas: resultado });
    return resultado;
  }

  return async function rutas(idDesde: string, idHasta: string): Promise<Rutas | null> {
    const ahora = now();
    const clave = `${idDesde}\u0000${idHasta}`;
    const guardado = cache.get(clave);
    if (guardado && guardado.vence > ahora.getTime()) return guardado.rutas;
    const indice = await deps.indice();
    const desde = indice?.porId.get(idDesde);
    const hasta = indice?.porId.get(idHasta);
    if (!indice || !desde || !hasta) return null;
    const otp = deps.otp;
    if (!otp) throw new Error('OTP is not configured');
    const turno = `${desde.id}\u0000${hasta.id}\u0000${Math.floor(ahora.getTime() / VIGENCIA_MS)}`;
    const previo = enCurso.get(turno);
    if (previo) return previo;
    if (planeando >= MAXIMO_PLANES) throw new RutasOcupadas();
    planeando += 1;
    const plan = planear(otp, indice, desde, hasta, ahora, clave).finally(() => {
      planeando -= 1;
      enCurso.delete(turno);
    });
    enCurso.set(turno, plan);
    return plan;
  };
}
