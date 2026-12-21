const url = process.env.TEST_DATABASE_URL;
if (!url)
  throw new Error(
    'TEST_DATABASE_URL is unset: run `pnpm --filter @mirador/api test:integration` (vitest.integration.config.ts sets it) or `scripts/with-db.sh`',
  );

export const adminUrl = url;
