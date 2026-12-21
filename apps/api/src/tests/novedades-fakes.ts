export type AlertaFalsa = {
  id: string;
  alertHeaderText: string | null;
  alertDescriptionText: string | null;
  alertEffect: string | null;
  activityPeriods: { start: string | null; end: string | null }[];
};

export function alerta(id: string, parcial: Partial<AlertaFalsa> = {}): AlertaFalsa {
  return {
    id,
    alertHeaderText: `Novedad ${id}`,
    alertDescriptionText: '',
    alertEffect: 'DETOUR',
    activityPeriods: [],
    ...parcial,
  };
}

export function periodo(start: string | null, end: string | null) {
  return { start, end };
}

/** One OTP pattern of `ruta` whose only stop time carries the given stop, station and route alerts. */
export function patronConAlertas(
  ruta: string,
  {
    parada = [],
    estacion = null,
    deRuta = [],
  }: { parada?: AlertaFalsa[]; estacion?: AlertaFalsa[] | null; deRuta?: AlertaFalsa[] } = {},
) {
  return {
    pattern: {
      headsign: 'Destino',
      route: { shortName: ruta, color: null },
      stops: [{ name: 'Origen' }, { name: 'Destino' }],
    },
    stoptimes: [
      {
        stop: {
          alerts: parada,
          parentStation: estacion === null ? null : { alerts: estacion },
        },
        trip: { route: { alerts: deRuta } },
      },
    ],
  };
}
