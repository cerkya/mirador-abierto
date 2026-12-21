export type LlamadaOtp = { url: string; query: string; variables: Record<string, unknown> };

export type RespuestaOtp = { status?: number; body: unknown } | Error;

export function otpFalso(responder: (llamada: LlamadaOtp) => RespuestaOtp) {
  const llamadas: LlamadaOtp[] = [];
  const fetchFalso: typeof fetch = async (input, init) => {
    const cuerpo = JSON.parse(String(init?.body));
    const llamada = { url: String(input), query: cuerpo.query, variables: cuerpo.variables ?? {} };
    llamadas.push(llamada);
    const respuesta = responder(llamada);
    if (respuesta instanceof Error) throw respuesta;
    return new Response(JSON.stringify(respuesta.body), {
      status: respuesta.status ?? 200,
      headers: { 'content-type': 'application/json' },
    });
  };
  return { fetch: fetchFalso, llamadas };
}

export const AHORA = new Date('2026-12-02T15:00:00Z');
export const DIA_SERVICIO = Date.UTC(2026, 11, 2, 5, 0, 0) / 1000;

export function segundosDelDia(iso: string): number {
  return Date.parse(iso) / 1000 - DIA_SERVICIO;
}

export function salidaOtp(iso: string) {
  return { serviceDay: DIA_SERVICIO, scheduledDeparture: segundosDelDia(iso) };
}

export function patron(
  ruta: string,
  paradas: string[],
  salidas: string[],
  parcial: { headsign?: string | null; color?: string | null } = {},
) {
  return {
    pattern: {
      headsign: parcial.headsign ?? null,
      route: { shortName: ruta, color: parcial.color === undefined ? null : parcial.color },
      stops: paradas.map((name) => ({ name })),
    },
    stoptimes: salidas.map(salidaOtp),
  };
}

export function datosEstacion(paradas: { stoptimesForPatterns: unknown[] }[] | null) {
  return { data: { station: paradas === null ? null : { stops: paradas } } };
}

export function datosRadio(
  cercanas: { distance: number; code: string | null; patrones: unknown[] }[],
) {
  return {
    data: {
      stopsByRadius: {
        edges: cercanas.map((c) => ({
          node: {
            distance: c.distance,
            stop: { gtfsId: `tm:${c.code}`, code: c.code, stoptimesForPatterns: c.patrones },
          },
        })),
      },
    },
  };
}
