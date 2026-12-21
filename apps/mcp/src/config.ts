/** Reads a positive integer environment variable, or fails at startup naming it. */
export function leerEntero(
  env: Record<string, string | undefined>,
  nombre: string,
  defecto: number,
): number {
  const valor = env[nombre];
  if (valor === undefined) return defecto;
  if (!/^\d+$/.test(valor) || Number(valor) <= 0)
    throw new Error(`${nombre} must be a positive integer`);
  return Number(valor);
}

/** The build's commit (or release) as the deployer sets it; `dev` when nothing is set. */
export function versionDe(env: Record<string, string | undefined>): string {
  for (const nombre of ['APP_VERSION', 'SOURCE_COMMIT', 'GIT_COMMIT_SHA']) {
    const valor = env[nombre]?.trim();
    if (valor) return valor;
  }
  return 'dev';
}
