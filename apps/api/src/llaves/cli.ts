import { parseArgs } from 'node:util';
import type { NuevaLlave, UsoDiario } from '../db/llaves.js';

export type ComandosLlaves = {
  crear: (nueva: NuevaLlave) => Promise<{ id: number; llave: string; prefijo: string }>;
  revocar: (id: number) => Promise<boolean>;
  uso: (rango: { desde: string; hasta: string }) => Promise<UsoDiario[]>;
};

export type Consola = { out: (linea: string) => void; err: (linea: string) => void };

const USO = [
  'Usage:',
  '  keys:create --project <name> --email <contact> [--per-minute <n>] [--daily-quota <n>]',
  '  keys:revoke <id>',
  '  keys:usage [--from YYYY-MM-DD] [--to YYYY-MM-DD]   (UTC days; default: the last 30)',
].join('\n');

const CORREO = /^[^\s@<>"]+@[^\s@<>"]+\.[^\s@<>"]+$/;
const DIA = /^\d{4}-\d{2}-\d{2}$/;
const ENTERO = /^[1-9]\d{0,8}$/;

class ErrorDeUso extends Error {}

function entero(valor: string | undefined, nombre: string): number | undefined {
  if (valor === undefined) return undefined;
  if (!ENTERO.test(valor)) throw new ErrorDeUso(`--${nombre} must be a whole number above 0.`);
  return Number(valor);
}

function dia(valor: string, nombre: string): string {
  if (!DIA.test(valor) || Number.isNaN(Date.parse(`${valor}T00:00:00Z`))) {
    throw new ErrorDeUso(`--${nombre} must be a day as YYYY-MM-DD.`);
  }
  return valor;
}

async function crear(args: string[], comandos: ComandosLlaves, consola: Consola) {
  const { values } = parseArgs({
    args,
    strict: true,
    options: {
      project: { type: 'string' },
      email: { type: 'string' },
      'per-minute': { type: 'string' },
      'daily-quota': { type: 'string' },
    },
  });
  const proyecto = values.project?.trim();
  if (!proyecto || proyecto.length > 120) {
    throw new ErrorDeUso('--project is required, up to 120 characters.');
  }
  const correo = values.email?.trim();
  if (!correo || !CORREO.test(correo)) throw new ErrorDeUso('--email must be an email address.');
  const nueva: NuevaLlave = { proyecto, correo };
  const porMinuto = entero(values['per-minute'], 'per-minute');
  const cuotaDiaria = entero(values['daily-quota'], 'daily-quota');
  if (porMinuto !== undefined) nueva.porMinuto = porMinuto;
  if (cuotaDiaria !== undefined) nueva.cuotaDiaria = cuotaDiaria;

  const { id, llave } = await comandos.crear(nueva);
  consola.out(`Created key id ${id} for "${proyecto}".`);
  consola.out('Send this key to the developer now. It is not stored and cannot be shown again:');
  consola.out(llave);
}

async function revocar(args: string[], comandos: ComandosLlaves, consola: Consola) {
  const { positionals } = parseArgs({ args, strict: true, allowPositionals: true, options: {} });
  const [texto, ...resto] = positionals;
  if (texto === undefined || resto.length > 0 || !ENTERO.test(texto)) {
    throw new ErrorDeUso('keys:revoke takes one key id.');
  }
  const id = Number(texto);
  if (!(await comandos.revocar(id))) {
    consola.err(`Key ${id} does not exist or is already revoked.`);
    return 1;
  }
  consola.out(`Key ${id} revoked.`);
  return 0;
}

async function uso(args: string[], comandos: ComandosLlaves, consola: Consola, now: () => Date) {
  const { values } = parseArgs({
    args,
    strict: true,
    options: { from: { type: 'string' }, to: { type: 'string' } },
  });
  const hoy = now();
  const hace29 = new Date(hoy.getTime() - 29 * 86_400_000);
  const desde =
    values.from === undefined ? hace29.toISOString().slice(0, 10) : dia(values.from, 'from');
  const hasta = values.to === undefined ? hoy.toISOString().slice(0, 10) : dia(values.to, 'to');
  const filas = await comandos.uso({ desde, hasta });
  consola.out('day\tkey_id\tprefix\tproject\tendpoint\trequests');
  for (const f of filas) {
    consola.out([f.dia, f.id, f.prefijo, f.proyecto, f.ruta, f.peticiones].join('\t'));
  }
}

/** Runs one admin key command. Answers the process exit code. */
export async function ejecutar(
  args: string[],
  comandos: ComandosLlaves,
  consola: Consola,
  now: () => Date = () => new Date(),
): Promise<number> {
  const [comando, ...resto] = args;
  try {
    if (comando === 'create') {
      await crear(resto, comandos, consola);
      return 0;
    }
    if (comando === 'revoke') return await revocar(resto, comandos, consola);
    if (comando === 'usage') {
      await uso(resto, comandos, consola, now);
      return 0;
    }
    consola.err(USO);
    return 1;
  } catch (error) {
    if (
      error instanceof ErrorDeUso ||
      (error as { code?: string }).code?.startsWith('ERR_PARSE_ARGS')
    ) {
      consola.err((error as Error).message);
      consola.err(USO);
      return 1;
    }
    throw error;
  }
}
