import { Client } from '@modelcontextprotocol/sdk/client/index.js';
import { StreamableHTTPClientTransport } from '@modelcontextprotocol/sdk/client/streamableHttp.js';
import { type AppOptions, createApp } from '../app.js';

export type Ruta = (url: URL, init: RequestInit | undefined) => Response | Promise<Response>;

export type FakeApi = {
  fetch: typeof fetch;
  llamadas: { url: URL; headers: Headers }[];
};

/** A fake Mirador API keyed by path; unknown paths answer 404. */
export function fakeApi(rutas: Record<string, Ruta>): FakeApi {
  const llamadas: FakeApi['llamadas'] = [];
  const falso = (async (input: string | URL | Request, init?: RequestInit) => {
    const url = new URL(input instanceof Request ? input.url : input.toString());
    llamadas.push({ url, headers: new Headers(init?.headers) });
    const ruta = rutas[url.pathname];
    if (!ruta) return json({ error: 'not_found' }, 404);
    return ruta(url, init);
  }) as typeof fetch;
  return { fetch: falso, llamadas };
}

export function json(body: unknown, status = 200, headers: Record<string, string> = {}) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { 'Content-Type': 'application/json', ...headers },
  });
}

/** A fetch that never answers until its signal aborts. */
export const colgado: Ruta = (_url, init) =>
  new Promise((_, reject) => {
    init?.signal?.addEventListener('abort', () => reject(init.signal?.reason));
  });

export function appCon(api: FakeApi, opciones: Partial<AppOptions> = {}) {
  return createApp({
    baseUrl: 'https://api.test',
    fetch: api.fetch,
    timeoutMs: 50,
    limitePorMinuto: 1000,
    ...opciones,
  });
}

type App = ReturnType<typeof createApp>;

export async function conectar(app: App, ip = '203.0.113.7') {
  const client = new Client({ name: 'test', version: '0' });
  const transport = new StreamableHTTPClientTransport(new URL('http://mcp.test/mcp'), {
    fetch: async (url, init) => app.request(url.toString(), init),
    requestInit: { headers: { 'CF-Connecting-IP': ip } },
  });
  await client.connect(transport);
  return client;
}

export type Resultado = {
  isError: boolean;
  aviso: string;
  datos: unknown;
  texto: string;
  fuente: string;
};

export async function llamar(
  client: Client,
  name: string,
  args: Record<string, unknown>,
): Promise<Resultado> {
  const r = await client.callTool({ name, arguments: args });
  const contenido = r.content as { type: string; text: string }[];
  const r0 = r.isError === true;
  const aviso = r0 ? '' : (contenido[0]?.text ?? '');
  const texto = (r0 ? contenido[0] : contenido[1])?.text ?? '';
  let datos: unknown = null;
  try {
    datos = JSON.parse(texto);
  } catch {}
  return { isError: r0, aviso, datos, texto, fuente: (r0 ? undefined : contenido[2])?.text ?? '' };
}
