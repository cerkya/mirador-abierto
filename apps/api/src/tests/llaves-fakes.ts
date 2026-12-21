import { generarLlave } from '../llaves/llave.js';
import type { LlaveGuardada, LlavesDeps } from '../llaves/types.js';

export type Uso = { id: number; dia: string; ruta: string };

export type LlavesFalsas = LlavesDeps & {
  llamadas: number;
  dias: Map<string, number>;
  usos: Uso[];
  emitir(parcial?: Partial<Omit<LlaveGuardada, 'hash' | 'id'>>): { llave: string; id: number };
};

export function llavesFalsas(): LlavesFalsas {
  const guardadas = new Map<string, LlaveGuardada>();
  const falsas: LlavesFalsas = {
    llamadas: 0,
    dias: new Map(),
    usos: [],
    emitir(parcial = {}) {
      const { llave, hash } = generarLlave();
      const id = guardadas.size + 1;
      guardadas.set(hash.toString('hex'), {
        id,
        hash,
        porMinuto: 60,
        cuotaDiaria: 10_000,
        revocada: false,
        ...parcial,
      });
      return { llave, id };
    },
    async buscar(hash) {
      falsas.llamadas += 1;
      return guardadas.get(hash.toString('hex')) ?? null;
    },
    async contarDia(id, dia, cuota) {
      falsas.llamadas += 1;
      const clave = `${id}:${dia}`;
      const n = falsas.dias.get(clave) ?? 0;
      if (n >= cuota) return false;
      falsas.dias.set(clave, n + 1);
      return true;
    },
    async registrarUso(id, dia, ruta) {
      falsas.llamadas += 1;
      falsas.usos.push({ id, dia, ruta });
    },
  };
  return falsas;
}
