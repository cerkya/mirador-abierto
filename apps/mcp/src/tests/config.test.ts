import { describe, expect, it } from 'vitest';
import { leerEntero, versionDe } from '../config.js';

describe('leerEntero', () => {
  it('uses the default when the variable is unset', () => {
    expect(leerEntero({}, 'PORT', 3000)).toBe(3000);
  });

  it('reads a positive integer', () => {
    expect(leerEntero({ PORT: '3001' }, 'PORT', 3000)).toBe(3001);
  });

  it('refuses anything else, naming the variable', () => {
    for (const v of ['abc', '0', '-5', '1.5', ''])
      expect(() => leerEntero({ RATE_LIMIT_PER_MINUTE: v }, 'RATE_LIMIT_PER_MINUTE', 60)).toThrow(
        'RATE_LIMIT_PER_MINUTE must be a positive integer',
      );
  });
});

describe('versionDe', () => {
  it('prefers APP_VERSION, then the commit variables, then dev', () => {
    expect(versionDe({ APP_VERSION: 'v1', SOURCE_COMMIT: 'abc' })).toBe('v1');
    expect(versionDe({ SOURCE_COMMIT: 'abc123' })).toBe('abc123');
    expect(versionDe({ GIT_COMMIT_SHA: 'def456' })).toBe('def456');
    expect(versionDe({ APP_VERSION: '', SOURCE_COMMIT: ' ', GIT_COMMIT_SHA: 'def456' })).toBe(
      'def456',
    );
    expect(versionDe({})).toBe('dev');
  });
});
