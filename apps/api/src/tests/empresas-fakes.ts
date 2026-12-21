import type { EmpresasDeps } from '../empresas/types.js';

export const sinEmpresas: EmpresasDeps = {
  buscar: async () => [],
  ficha: async () => ({
    rues: null,
    sfc: null,
    supersolidaria: null,
    seguro: false,
    multas: { total: 0, ultima: null },
    sic: { total: 0, ultima: null },
  }),
};
