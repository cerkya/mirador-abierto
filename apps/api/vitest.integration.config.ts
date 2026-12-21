import { defineConfig } from 'vitest/config';
import { testDatabaseUrl } from '../../scripts/db-env.mjs';

export default defineConfig({
  test: {
    allowOnly: false,
    environment: 'node',
    include: ['src/tests/integration/**/*.test.ts'],
    fileParallelism: false,
    env: { TEST_DATABASE_URL: testDatabaseUrl() },
  },
});
