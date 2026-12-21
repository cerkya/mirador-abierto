import { describe, expect, it } from 'vitest';
import { type ComandosLlaves, ejecutar } from '../llaves/cli.js';

function consola() {
  const salida: string[] = [];
  const errores: string[] = [];
  return {
    salida,
    errores,
    out: (l: string) => salida.push(l),
    err: (l: string) => errores.push(l),
  };
}

function comandos(registro: unknown[] = []): ComandosLlaves {
  return {
    crear: async (nueva) => {
      registro.push(['crear', nueva]);
      return { id: 7, llave: 'mir_live_SECRETO', prefijo: 'mir_live_SECRE' };
    },
    revocar: async (id) => {
      registro.push(['revocar', id]);
      return id === 7;
    },
    uso: async (rango) => {
      registro.push(['uso', rango]);
      return [
        {
          dia: '2026-11-30',
          id: 7,
          prefijo: 'mir_live_SECRE',
          proyecto: 'P',
          ruta: '/v1/precios',
          peticiones: 3,
        },
      ];
    },
  };
}

describe('keys CLI', () => {
  it('creates a key with the project, contact and limits, and prints the secret once', async () => {
    const registro: unknown[] = [];
    const c = consola();
    const codigo = await ejecutar(
      [
        'create',
        '--project',
        'Datos abiertos',
        '--email',
        'dev@ejemplo.co',
        '--per-minute',
        '30',
        '--daily-quota',
        '500',
      ],
      comandos(registro),
      c,
    );
    expect(codigo).toBe(0);
    expect(registro).toEqual([
      [
        'crear',
        { proyecto: 'Datos abiertos', correo: 'dev@ejemplo.co', porMinuto: 30, cuotaDiaria: 500 },
      ],
    ]);
    expect(c.salida.join('\n').match(/mir_live_SECRETO/g)).toHaveLength(1);
    expect(c.salida.join('\n')).toContain('id 7');
    expect(c.errores).toEqual([]);
  });

  it('leaves the limits to the defaults when not given', async () => {
    const registro: unknown[] = [];
    await ejecutar(
      ['create', '--project', 'P', '--email', 'a@b.co'],
      comandos(registro),
      consola(),
    );
    expect(registro).toEqual([['crear', { proyecto: 'P', correo: 'a@b.co' }]]);
  });

  it.each([
    [['create', '--email', 'a@b.co']],
    [['create', '--project', 'P']],
    [['create', '--project', 'P', '--email', 'no-es-correo']],
    [['create', '--project', ' ', '--email', 'a@b.co']],
    [['create', '--project', 'x'.repeat(121), '--email', 'a@b.co']],
    [['create', '--project', 'P', '--email', 'a@b.co', '--per-minute', '0']],
    [['create', '--project', 'P', '--email', 'a@b.co', '--daily-quota', '1.5']],
    [['revoke']],
    [['revoke', 'abc']],
    [['usage', '--from', '30-11-2026']],
    [['nope']],
    [[]],
  ])('refuses %j with exit code 1 and creates nothing', async (args) => {
    const registro: unknown[] = [];
    const c = consola();
    expect(await ejecutar(args, comandos(registro), c)).toBe(1);
    expect(registro).toEqual([]);
    expect(c.errores.length).toBeGreaterThan(0);
  });

  it('revokes a key by id', async () => {
    const registro: unknown[] = [];
    const c = consola();
    expect(await ejecutar(['revoke', '7'], comandos(registro), c)).toBe(0);
    expect(registro).toEqual([['revocar', 7]]);
    expect(c.salida).toEqual(['Key 7 revoked.']);
  });

  it('fails when the key does not exist or was already revoked', async () => {
    const c = consola();
    expect(await ejecutar(['revoke', '8'], comandos(), c)).toBe(1);
    expect(c.errores).toEqual(['Key 8 does not exist or is already revoked.']);
  });

  it('prints usage per day, key and route as tab-separated lines', async () => {
    const registro: unknown[] = [];
    const c = consola();
    expect(
      await ejecutar(
        ['usage', '--from', '2026-11-01', '--to', '2026-11-30'],
        comandos(registro),
        c,
      ),
    ).toBe(0);
    expect(registro).toEqual([['uso', { desde: '2026-11-01', hasta: '2026-11-30' }]]);
    expect(c.salida).toEqual([
      'day\tkey_id\tprefix\tproject\tendpoint\trequests',
      '2026-11-30\t7\tmir_live_SECRE\tP\t/v1/precios\t3',
    ]);
  });

  it('reads the last 30 UTC days when no range is given', async () => {
    const registro: unknown[] = [];
    await ejecutar(
      ['usage'],
      comandos(registro),
      consola(),
      () => new Date('2026-11-30T23:30:00Z'),
    );
    expect(registro).toEqual([['uso', { desde: '2026-11-01', hasta: '2026-11-30' }]]);
  });
});
