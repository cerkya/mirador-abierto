export type OpcionesConsulta = { timeoutMs?: number };

export type OtpClient = {
  consultar<T>(
    query: string,
    variables: Record<string, unknown>,
    opciones?: OpcionesConsulta,
  ): Promise<T>;
};

export type OtpConfig = {
  baseUrl: string;
  fetch?: typeof fetch;
  timeoutMs?: number;
};

const TIMEOUT_POR_DEFECTO_MS = 4000;

/** Sends GraphQL queries to the internal OpenTripPlanner service; every failure rejects. */
export function createOtpClient({
  baseUrl,
  fetch: llamar = fetch,
  timeoutMs = TIMEOUT_POR_DEFECTO_MS,
}: OtpConfig): OtpClient {
  const url = `${baseUrl.replace(/\/+$/, '')}/otp/gtfs/v1`;
  return {
    async consultar<T>(
      query: string,
      variables: Record<string, unknown>,
      opciones: OpcionesConsulta = {},
    ): Promise<T> {
      const res = await llamar(url, {
        method: 'POST',
        headers: { 'content-type': 'application/json' },
        body: JSON.stringify({ query, variables }),
        signal: AbortSignal.timeout(opciones.timeoutMs ?? timeoutMs),
      });
      if (!res.ok) throw new Error(`OTP answered ${res.status}`);
      const cuerpo = (await res.json()) as { data?: T; errors?: unknown[] };
      if (cuerpo.errors?.length || cuerpo.data == null) throw new Error('OTP answered with errors');
      return cuerpo.data;
    },
  };
}
