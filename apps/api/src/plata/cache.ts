import type { ConsultaPlata, DatosPlata, PlataDeps } from './types.js';

export const MAX_ENTRADAS = 500;
export const MAX_CONSULTAS_PLATA = 1;
export const MAX_EN_ESPERA = 20;
export const ESPERA_MAX_MS = 2500;
export const VIGENCIA_FALLA_MS = 30_000;
export const REINTENTO_PLATA_S = 5;

export class PlataOcupada extends Error {
  readonly segundos = REINTENTO_PLATA_S;

  constructor() {
    super('plata queries are at their limit');
  }
}

function guardar<V>(tabla: Map<string, V>, llave: string, valor: V) {
  tabla.delete(llave);
  if (tabla.size >= MAX_ENTRADAS) tabla.delete(tabla.keys().next().value as string);
  tabla.set(llave, valor);
}

function createCupos() {
  let libres = MAX_CONSULTAS_PLATA;
  const fila: (() => void)[] = [];

  function soltar() {
    const siguiente = fila.shift();
    if (siguiente) siguiente();
    else libres += 1;
  }

  function tomar(): Promise<void> {
    if (libres > 0) {
      libres -= 1;
      return Promise.resolve();
    }
    if (fila.length >= MAX_EN_ESPERA) return Promise.reject(new PlataOcupada());
    return new Promise((listo, falla) => {
      const turno = () => {
        clearTimeout(reloj);
        listo();
      };
      const reloj = setTimeout(() => {
        fila.splice(fila.indexOf(turno), 1);
        falla(new PlataOcupada());
      }, ESPERA_MAX_MS);
      fila.push(turno);
    });
  }

  return async function conCupo<T>(trabajo: () => Promise<T>): Promise<T> {
    await tomar();
    try {
      return await trabajo();
    } finally {
      soltar();
    }
  };
}

/**
 * Remembers each (town, year) answer until the next successful SECOP import (the `version`
 * date), and each failure for `VIGENCIA_FALLA_MS`, so repeated calls during an outage reach no
 * database. Work that reaches the database for a town not yet answered (the import date and the
 * summary) runs at most `MAX_CONSULTAS_PLATA` at a time; other callers wait up to
 * `ESPERA_MAX_MS`, at most `MAX_EN_ESPERA` of them, and are refused with `PlataOcupada` beyond
 * that. The turn is freed only when the work settles; the database's
 * statement timeout bounds how long that takes.
 * Nothing is kept before the first import, and the oldest entry goes when a table is full.
 */
export function createCachePlata(deps: PlataDeps, reloj: () => number = Date.now) {
  let clave: number | null = null;
  let listas = new Map<string, DatosPlata | null>();
  const enCurso = new Map<string, Promise<DatosPlata | null>>();
  const fallas = new Map<string, number>();
  const conCupo = createCupos();

  function vigente(version: Date | null): boolean {
    if (!version) return false;
    if (version.getTime() !== clave) {
      clave = version.getTime();
      listas = new Map();
    }
    return true;
  }

  async function consultar(consulta: ConsultaPlata, llave: string): Promise<DatosPlata | null> {
    const version = await deps.version();
    if (!vigente(version)) return deps.resumir(consulta);
    if (listas.has(llave)) return listas.get(llave) ?? null;
    const desde = clave;
    const datos = await deps.resumir(consulta);
    if (clave === desde) guardar(listas, llave, datos);
    return datos;
  }

  async function responder(consulta: ConsultaPlata, llave: string): Promise<DatosPlata | null> {
    const previa = enCurso.get(llave);
    if (previa) return previa;
    if (listas.has(llave) && vigente(await deps.version()) && listas.has(llave))
      return listas.get(llave) ?? null;
    const encontrada = enCurso.get(llave);
    if (encontrada) return encontrada;
    const promesa = conCupo(() => consultar(consulta, llave)).finally(() => {
      if (enCurso.get(llave) === promesa) enCurso.delete(llave);
    });
    enCurso.set(llave, promesa);
    return promesa;
  }

  return async function resumir(consulta: ConsultaPlata): Promise<DatosPlata | null> {
    const llave = `${consulta.anio}:${consulta.ciudad}`;
    const vence = fallas.get(llave);
    if (vence !== undefined) {
      if (reloj() < vence) throw new Error('plata failed recently');
      fallas.delete(llave);
    }
    try {
      return await responder(consulta, llave);
    } catch (error) {
      if (!(error instanceof PlataOcupada)) guardar(fallas, llave, reloj() + VIGENCIA_FALLA_MS);
      throw error;
    }
  };
}
