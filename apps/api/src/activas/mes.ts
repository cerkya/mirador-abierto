const DESFASE_BOGOTA_MS = 5 * 3_600_000;

export function mesBogota(ahora: Date): string {
  return new Date(ahora.getTime() - DESFASE_BOGOTA_MS).toISOString().slice(0, 7);
}
