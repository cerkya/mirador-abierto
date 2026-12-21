import { createHash } from 'node:crypto';
import { promisify } from 'node:util';
import { gzip } from 'node:zlib';
import type { EstadoRegistro, FilaRegistro, ItemCatalogo, MedicamentosDeps } from './types.js';

const gzipAsync = promisify(gzip);
const FECHA_EEUU = /^(\d{2})\/(\d{2})\/(\d{4})$/;
const FECHA_ISO = /^(\d{4})-(\d{2})-(\d{2})/;
const ANIO_SIN_VENCIMIENTO = 3000;

export type EntradaCatalogo = { etag: string; cuerpo: Uint8Array<ArrayBuffer> };

function texto(valor: string | null | undefined): string | null {
  const limpio = valor?.replace(/\s+/g, ' ').trim();
  return limpio ? limpio : null;
}

function unicos(valores: string[]): string[] {
  return [...new Set(valores.map(texto).filter((v): v is string => v !== null))];
}

function estadoDe(valor: string | null): EstadoRegistro {
  const normal = (texto(valor) ?? '').normalize('NFD').replace(/\p{M}/gu, '').toLowerCase();
  if (normal === 'vigente') return 'vigente';
  if (normal === 'vencido') return 'vencido';
  return 'otro';
}

function fechaValida(anio: string, mes: string, dia: string): string | null {
  if (Number(anio) >= ANIO_SIN_VENCIMIENTO) return null;
  const fecha = new Date(`${anio}-${mes}-${dia}T00:00:00Z`);
  const iso = `${anio}-${mes}-${dia}`;
  return Number.isNaN(fecha.getTime()) || fecha.toISOString().slice(0, 10) !== iso ? null : iso;
}

function fechaDe(valor: string): string | null {
  const limpio = valor.trim();
  const eeuu = FECHA_EEUU.exec(limpio);
  if (eeuu) return fechaValida(eeuu[3] as string, eeuu[1] as string, eeuu[2] as string);
  const iso = FECHA_ISO.exec(limpio);
  return iso ? fechaValida(iso[1] as string, iso[2] as string, iso[3] as string) : null;
}

function venceDe(vencimientos: string[]): string | null {
  const fechas = vencimientos.map(fechaDe).filter((f): f is string => f !== null);
  return fechas.sort().at(-1) ?? null;
}

export function armarItem(fila: FilaRegistro): ItemCatalogo {
  return {
    registro: fila.registro.trim(),
    producto: texto(fila.producto) ?? '',
    titular: texto(fila.titular) ?? '',
    estado: estadoDe(fila.estadoregistro),
    vence: venceDe(fila.vencimientos),
    principios: unicos(fila.principios).sort(),
    forma: texto(fila.forma),
    via: texto(fila.via),
    presentaciones: unicos(fila.presentaciones),
  };
}

async function construir(deps: MedicamentosDeps, generado: Date): Promise<EntradaCatalogo> {
  const items = (await deps.filas()).map(armarItem);
  items.sort((a, b) => (a.registro < b.registro ? -1 : a.registro > b.registro ? 1 : 0));
  const comprimido = await gzipAsync(JSON.stringify({ generado: generado.toISOString(), items }), {
    level: 9,
  });
  const cuerpo = Uint8Array.from(comprimido);
  const etag = `"${createHash('sha256').update(cuerpo).digest('hex').slice(0, 32)}"`;
  return { etag, cuerpo };
}

/**
 * Serves the gzipped medicine catalog, rebuilding it only when the latest
 * successful INVIMA import (the `version` date) changes.
 */
export function createCatalogo(deps: MedicamentosDeps) {
  let listo: { clave: number; entrada: EntradaCatalogo } | null = null;
  let enCurso: { clave: number; promesa: Promise<EntradaCatalogo> } | null = null;

  return async function obtener(): Promise<EntradaCatalogo | null> {
    const version = await deps.version();
    if (!version) return null;
    const clave = version.getTime();
    if (listo?.clave === clave) return listo.entrada;
    if (enCurso?.clave === clave) return enCurso.promesa;
    const promesa = construir(deps, version)
      .then((entrada) => {
        listo = { clave, entrada };
        return entrada;
      })
      .finally(() => {
        if (enCurso?.promesa === promesa) enCurso = null;
      });
    enCurso = { clave, promesa };
    return promesa;
  };
}
