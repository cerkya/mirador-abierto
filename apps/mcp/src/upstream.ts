export type FalloUpstream = 'caido' | 'lento' | 'invalido';

/** A failed call to the Mirador API, with the kind of failure the tools explain. */
export class ErrorUpstream extends Error {
  constructor(readonly tipo: FalloUpstream) {
    super(tipo);
  }
}

export type Catalogo<T> = { tipo: 'igual' } | { tipo: 'nuevo'; etag: string | null; datos: T };

export type Upstream = {
  json: <T>(ruta: string, query?: Record<string, string | undefined>) => Promise<T>;
  catalogo: <T>(ruta: string, etag: string | null) => Promise<Catalogo<T>>;
};

export type OpcionesUpstream = {
  baseUrl: string;
  fetch: typeof fetch;
  timeoutMs: number;
  maxBytes: number;
  token?: string;
};

export function createUpstream({
  baseUrl,
  fetch,
  timeoutMs,
  maxBytes,
  token,
}: OpcionesUpstream): Upstream {
  async function pedir(
    ruta: string,
    query: Record<string, string | undefined>,
    etag: string | null,
  ) {
    const url = new URL(ruta, baseUrl);
    for (const [k, v] of Object.entries(query)) if (v !== undefined) url.searchParams.set(k, v);
    const headers: Record<string, string> = { Accept: 'application/json' };
    if (token) headers.Authorization = `Bearer ${token}`;
    if (etag) headers['If-None-Match'] = etag;
    const signal = AbortSignal.timeout(timeoutMs);
    try {
      const res = await fetch(url, { headers, signal });
      if (res.status === 304) return { res, cuerpo: null };
      if (res.status === 400) throw new ErrorUpstream('invalido');
      if (!res.ok) throw new ErrorUpstream('caido');
      return { res, cuerpo: JSON.parse(await leerConTope(res, maxBytes)) as unknown };
    } catch (e) {
      if (e instanceof ErrorUpstream) throw e;
      throw new ErrorUpstream(signal.aborted ? 'lento' : 'caido');
    }
  }

  return {
    async json<T>(ruta: string, query: Record<string, string | undefined> = {}) {
      return (await pedir(ruta, query, null)).cuerpo as T;
    },
    async catalogo<T>(ruta: string, etag: string | null): Promise<Catalogo<T>> {
      const { res, cuerpo } = await pedir(ruta, {}, etag);
      if (cuerpo === null) return { tipo: 'igual' };
      return { tipo: 'nuevo', etag: res.headers.get('ETag'), datos: cuerpo as T };
    },
  };
}

async function leerConTope(res: Response, maxBytes: number): Promise<string> {
  if (!res.body) return '';
  const reader = res.body.getReader();
  const partes: Uint8Array[] = [];
  let total = 0;
  for (;;) {
    const { done, value } = await reader.read();
    if (done) break;
    total += value.byteLength;
    if (total > maxBytes) {
      await reader.cancel();
      throw new ErrorUpstream('caido');
    }
    partes.push(value);
  }
  return new TextDecoder().decode(Buffer.concat(partes));
}
