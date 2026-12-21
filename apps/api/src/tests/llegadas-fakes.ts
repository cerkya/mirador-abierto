import { type LlamadaOtp, otpFalso, type RespuestaOtp } from './salidas-fakes.js';

const BOGOTA_S = -5 * 3600;

function diaDeServicio(segundos: number): number {
  return Math.floor((segundos + BOGOTA_S) / 86_400) * 86_400 - BOGOTA_S;
}

export function horaOtp(iso: string, { realtime = true }: { realtime?: boolean } = {}) {
  const segundos = Date.parse(iso) / 1000;
  const serviceDay = diaDeServicio(segundos);
  return {
    serviceDay,
    scheduledDeparture: segundos - serviceDay - 120,
    realtime,
    realtimeArrival: segundos - serviceDay,
    realtimeDeparture: segundos - serviceDay,
    realtimeState: realtime ? 'UPDATED' : 'SCHEDULED',
    trip: { gtfsId: 'tm:TTC160720.4.14053', tripShortName: 'S10473' },
    vehicle: { label: 'S10473', plate: 'GUW897', id: '44473' },
  };
}

export function patronVivo(
  ruta: string,
  hacia: string,
  horas: ReturnType<typeof horaOtp>[],
  { headsign = true }: { headsign?: boolean } = {},
) {
  return {
    pattern: {
      headsign: headsign ? hacia : null,
      route: { shortName: ruta, color: null, gtfsId: 'tm:14053' },
      stops: [{ name: 'Origen' }, { name: hacia }],
    },
    stoptimes: horas,
  };
}

export function otpRetenido(responder: (llamada: LlamadaOtp) => RespuestaOtp) {
  const base = otpFalso(responder);
  const pendientes: (() => void)[] = [];
  const fetchRetenido: typeof fetch = async (input, init) => {
    const respuesta = base.fetch(input, init);
    await new Promise<void>((soltar) => pendientes.push(soltar));
    return respuesta;
  };
  function soltar() {
    for (const s of pendientes.splice(0)) s();
  }
  return { fetch: fetchRetenido, llamadas: base.llamadas, soltar };
}
