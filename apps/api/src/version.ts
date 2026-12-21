/** The build's commit (or release) as the deployer sets it; `dev` when nothing is set. */
export function versionDe(env: Record<string, string | undefined>): string {
  for (const nombre of ['APP_VERSION', 'SOURCE_COMMIT', 'GIT_COMMIT_SHA']) {
    const valor = env[nombre]?.trim();
    if (valor) return valor;
  }
  return 'dev';
}
