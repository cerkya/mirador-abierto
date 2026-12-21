/** A stored API key as the request check sees it. The secret itself is never stored. */
export type LlaveGuardada = {
  id: number;
  hash: Buffer;
  porMinuto: number;
  cuotaDiaria: number;
  revocada: boolean;
};

/**
 * Storage the request check needs. `contarDia` adds one request to the key's day
 * and answers false, without adding, once the day already holds `cuota` requests.
 */
export type LlavesDeps = {
  buscar: (hash: Buffer) => Promise<LlaveGuardada | null>;
  contarDia: (id: number, dia: string, cuota: number) => Promise<boolean>;
  registrarUso: (id: number, dia: string, ruta: string) => Promise<void>;
};

export const sinLlaves: LlavesDeps = {
  buscar: async () => null,
  contarDia: async () => false,
  registrarUso: async () => {},
};
