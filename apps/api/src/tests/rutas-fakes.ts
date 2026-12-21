import type { LlamadaOtp, RespuestaOtp } from './salidas-fakes.js';

export type ParadaGtfs = {
  gtfsId: string;
  code: string | null;
  name: string;
  parentStation: { gtfsId: string; name: string } | null;
};

export type LugarGtfs = { name: string | null; lat: number; lon: number; stop: ParadaGtfs | null };

export function bogota(hora: string, dia = '2026-12-02'): string {
  return `${dia}T${hora}:00-05:00`;
}

export function plataforma(estacion: string, nombre: string, sufijo = 'A'): ParadaGtfs {
  return {
    gtfsId: `tm:${estacion}${sufijo}`,
    code: null,
    name: `${nombre} ${sufijo}`,
    parentStation: { gtfsId: `tm:${estacion}`, name: nombre },
  };
}

export function zonal(codigo: string, nombre: string): ParadaGtfs {
  return { gtfsId: `tm:z${codigo}`, code: `${codigo}_TM`, name: nombre, parentStation: null };
}

export function lugar(parada: ParadaGtfs | null, nombre: string | null = parada?.name ?? null) {
  return { name: nombre, lat: 4.6, lon: -74.07, stop: parada };
}

export function caminar(
  desde: LugarGtfs,
  hasta: LugarGtfs,
  inicio: string,
  segundos: number,
  metros: number,
) {
  const fin = new Date(Date.parse(inicio) + segundos * 1000).toISOString();
  return {
    mode: 'WALK',
    transitLeg: false,
    distance: metros,
    duration: segundos,
    headsign: null,
    start: { scheduledTime: inicio },
    end: { scheduledTime: fin },
    from: desde,
    to: hasta,
    route: null,
    trip: null,
    stopCalls: [],
  };
}

export function bus(
  ruta: string,
  sube: ParadaGtfs,
  baja: ParadaGtfs,
  inicio: string,
  fin: string,
  parcial: {
    color?: string | null;
    headsign?: string | null;
    paradas?: number;
    patron?: { name: string; parentStation: { name: string } | null }[];
  } = {},
) {
  const paradas = parcial.paradas ?? 2;
  return {
    mode: 'BUS',
    transitLeg: true,
    distance: 4000,
    duration: (Date.parse(fin) - Date.parse(inicio)) / 1000,
    headsign: parcial.headsign ?? null,
    start: { scheduledTime: inicio },
    end: { scheduledTime: fin },
    from: lugar(sube),
    to: lugar(baja),
    route: { shortName: ruta, longName: null, color: parcial.color ?? null },
    trip: {
      pattern: {
        stops: parcial.patron ?? [
          { name: sube.name, parentStation: sube.parentStation },
          { name: baja.name, parentStation: baja.parentStation },
        ],
      },
    },
    stopCalls: Array.from({ length: paradas + 1 }, () => ({
      stopLocation: { __typename: 'Stop' },
    })),
  };
}

export function itinerario(
  legs: { start: { scheduledTime: string }; end: { scheduledTime: string } }[],
  transbordos = 0,
) {
  return {
    start: legs[0]?.start.scheduledTime,
    end: legs[legs.length - 1]?.end.scheduledTime,
    numberOfTransfers: transbordos,
    legs,
  };
}

export function datosPlan(itinerarios: unknown[], errores: string[] = []) {
  return {
    data: {
      planConnection: {
        routingErrors: errores.map((code) => ({ code, description: code })),
        edges: itinerarios.map((node, i) => ({ cursor: `c${i}`, node })),
      },
    },
  };
}

export function datosEstacionId(gtfsId: string | null) {
  return {
    data: { station: gtfsId === null ? null : { gtfsId, stops: [{ gtfsId: `${gtfsId}-1` }] } },
  };
}

export function datosCercanas(
  cercanas: { distance: number; gtfsId: string; code: string | null }[],
) {
  return {
    data: {
      stopsByRadius: {
        edges: cercanas.map((c) => ({
          node: { distance: c.distance, stop: { gtfsId: c.gtfsId, code: c.code } },
        })),
      },
    },
  };
}

export type RespuestasOtp = {
  plan: RespuestaOtp | ((llamada: LlamadaOtp) => RespuestaOtp);
  estacion?: (id: string) => RespuestaOtp;
  cercanas?: (llamada: LlamadaOtp) => RespuestaOtp;
};

export function responderOtp(r: RespuestasOtp) {
  return (llamada: LlamadaOtp): RespuestaOtp => {
    if (llamada.query.includes('planConnection'))
      return typeof r.plan === 'function' ? r.plan(llamada) : r.plan;
    if (llamada.query.includes('station('))
      return r.estacion
        ? r.estacion(String(llamada.variables.id))
        : { body: datosEstacionId(String(llamada.variables.id)) };
    if (llamada.query.includes('stopsByRadius'))
      return r.cercanas ? r.cercanas(llamada) : { body: datosCercanas([]) };
    return new Error(`unexpected query ${llamada.query}`);
  };
}
