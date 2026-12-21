import { configDefaults, defineConfig } from 'vitest/config';

export default defineConfig({
  test: {
    allowOnly: false,
    environment: 'node',
    include: ['src/tests/**/*.test.ts'],
    exclude: ['src/tests/integration/**'],
    forceRerunTriggers: [...configDefaults.forceRerunTriggers, '**/contract/**'],
  },
});
