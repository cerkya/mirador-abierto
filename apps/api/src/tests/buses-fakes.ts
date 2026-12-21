export type EstadoParada = 'INCOMING_AT' | 'IN_TRANSIT_TO' | 'STOPPED_AT';

export type VehiculoFalso = {
  vehicleId: string;
  label: string;
  lat: number | null;
  lon: number | null;
  lastUpdate: string | null;
  stopRelationship: { status: EstadoParada; stop: { gtfsId: string } } | null;
  trip: { gtfsId: string };
};

/** A vehicle OTP reports at `lat`/`lon`, heading to or at `parada`, with ids the API must drop. */
export function vehiculo(
  lat: number | null,
  lon: number | null,
  {
    parada = null,
    estado = 'IN_TRANSIT_TO',
    lastUpdate = '2026-12-14T09:42:50-05:00',
    id = 'tm:44473',
  }: {
    parada?: string | null;
    estado?: EstadoParada;
    lastUpdate?: string | null;
    id?: string;
  } = {},
): VehiculoFalso {
  return {
    vehicleId: id,
    label: 'GUW897',
    lat,
    lon,
    lastUpdate,
    stopRelationship: parada === null ? null : { status: estado, stop: { gtfsId: parada } },
    trip: { gtfsId: 'tm:TTC160720.4.14053' },
  };
}

/**
 * One OTP pattern of `ruta` through `paradas` (GTFS ids) whose stop time is at position `aqui`,
 * carrying the given vehicles.
 */
export function patronConBuses(
  ruta: string,
  paradas: string[],
  aqui: number,
  buses: VehiculoFalso[],
  codigo = `tm:${ruta}:0:01`,
) {
  return {
    pattern: {
      headsign: 'Destino',
      route: { shortName: ruta, color: null },
      stops: paradas.map((name) => ({ name })),
    },
    stoptimes: [
      {
        stopPositionInPattern: aqui,
        stop: { gtfsId: paradas[aqui] },
        trip: {
          gtfsId: 'tm:TTC160720.4.14053',
          pattern: {
            code: codigo,
            stops: paradas.map((gtfsId) => ({ gtfsId })),
            vehiclePositions: buses,
          },
        },
      },
    ],
  };
}
