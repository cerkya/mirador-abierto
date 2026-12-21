export type WebConfig = {
  baseUrl: string;
  androidSha256: string[];
  tiendaUrl: string | null;
};

const BASE_POR_DEFECTO = 'https://api-mirador.cerkya.com';

/** Reads the share pages' settings from the environment. */
export function webConfigDe(env: Record<string, string | undefined>): WebConfig {
  const base = env.PUBLIC_BASE_URL?.trim() || BASE_POR_DEFECTO;
  return {
    baseUrl: base.replace(/\/+$/, ''),
    androidSha256: (env.ANDROID_CERT_SHA256 ?? '')
      .split(',')
      .map((huella) => huella.trim())
      .filter((huella) => huella.length > 0),
    tiendaUrl: env.ANDROID_STORE_URL?.trim() || null,
  };
}
