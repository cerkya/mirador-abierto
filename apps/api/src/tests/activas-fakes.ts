import type { ActivasDeps } from '../activas/types.js';

export const sinActivas: ActivasDeps = {
  contar: async () => {},
};

export function conActivas() {
  const llamadas: unknown[][] = [];
  const deps: ActivasDeps = {
    contar: async (...args) => {
      llamadas.push(args);
    },
  };
  return { deps, llamadas };
}
