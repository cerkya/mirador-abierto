import { McpServer } from '@modelcontextprotocol/sdk/server/mcp.js';
import { WebStandardStreamableHTTPServerTransport } from '@modelcontextprotocol/sdk/server/webStandardStreamableHttp.js';
import { Hono, type MiddlewareHandler } from 'hono';
import { bodyLimit } from 'hono/body-limit';
import { limitePorIp } from './rate-limit.js';
import { crearHerramientas, type Herramienta } from './tools.js';
import { createUpstream } from './upstream.js';

export type AppOptions = {
  baseUrl: string;
  fetch: typeof fetch;
  timeoutMs: number;
  limitePorMinuto: number;
  maxCatalogoBytes: number;
  version: string;
  tokenApi?: string;
  now: () => Date;
  /** Middleware run on `/mcp` after the rate limit and before MCP, such as an API key check. */
  guards: MiddlewareHandler[];
};

const MAX_CUERPO_BYTES = 64 * 1024;

const sinLotes: MiddlewareHandler = async (c, next) => {
  const cuerpo: unknown = await c.req.raw
    .clone()
    .json()
    .catch(() => null);
  if (!Array.isArray(cuerpo)) return next();
  return c.json(
    {
      jsonrpc: '2.0',
      error: {
        code: -32600,
        message: 'No se aceptan lotes de mensajes. Envía una consulta por solicitud.',
      },
      id: null,
    },
    400,
  );
};

function servidor(herramientas: Herramienta[], version: string): McpServer {
  const server = new McpServer({ name: 'mirador', version });
  for (const h of herramientas) {
    server.registerTool(
      h.nombre,
      {
        title: h.titulo,
        description: h.descripcion,
        inputSchema: h.entrada,
        annotations: { readOnlyHint: true, openWorldHint: false },
      },
      (args: unknown) => h.ejecutar(args as never),
    );
  }
  return server;
}

/** The MCP server over stateless Streamable HTTP at `/mcp`, reading the public Mirador API. */
export function createApp(opciones: Partial<AppOptions> & Pick<AppOptions, 'baseUrl'>) {
  const {
    baseUrl,
    fetch: fetchFn = fetch,
    timeoutMs = 8000,
    limitePorMinuto = 60,
    maxCatalogoBytes = 64 * 1024 * 1024,
    version = 'dev',
    tokenApi,
    now = () => new Date(),
    guards = [],
  } = opciones;
  const upstream = createUpstream({
    baseUrl,
    fetch: fetchFn,
    timeoutMs,
    maxBytes: maxCatalogoBytes,
    token: tokenApi,
  });
  const herramientas = crearHerramientas(upstream, now);
  const app = new Hono();

  app.get('/healthz', (c) => c.json({ status: 'ok', version }));

  app.post(
    '/mcp',
    limitePorIp(limitePorMinuto, now),
    bodyLimit({
      maxSize: MAX_CUERPO_BYTES,
      onError: (c) => c.json({ error: 'cuerpo_muy_grande' }, 413),
    }),
    sinLotes,
    ...guards,
    async (c) => {
      const server = servidor(herramientas, version);
      const transport = new WebStandardStreamableHTTPServerTransport({
        sessionIdGenerator: undefined,
        enableJsonResponse: true,
      });
      await server.connect(transport);
      try {
        return await transport.handleRequest(c.req.raw);
      } finally {
        await server.close();
      }
    },
  );

  app.on(['GET', 'DELETE'], '/mcp', (c) =>
    c.json(
      { jsonrpc: '2.0', error: { code: -32000, message: 'Method not allowed.' }, id: null },
      405,
      {
        Allow: 'POST',
      },
    ),
  );

  app.notFound((c) => c.json({ error: 'not_found' }, 404));

  return app;
}
