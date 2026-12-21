import { describe, expect, it } from 'vitest';
import { limiteAnonimo } from '../llaves/anonimos.js';

const T0 = Date.UTC(2026, 11, 21, 13);

describe('keyless limit under address rotation', () => {
  it('counts one IPv6 /64 as one client', () => {
    const limite = limiteAnonimo(30);
    let served = 0;
    for (let i = 0; i < 100; i++) {
      if (limite(`2001:db8:1:2::${(i + 1).toString(16)}`, T0) === 0) served += 1;
    }
    expect(served).toBe(30);
  });

  it('still serves a client it has not seen when the table is full', () => {
    const limite = limiteAnonimo(30, 100);
    for (let i = 0; i < 100; i++) limite(`198.51.100.${i}`, T0);
    expect(limite('190.85.1.1', T0 + 2000)).toBe(0);
  });
});
