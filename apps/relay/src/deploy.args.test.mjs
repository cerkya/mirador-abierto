import { spawnSync } from 'node:child_process';
import {
  chmodSync,
  copyFileSync,
  existsSync,
  mkdirSync,
  mkdtempSync,
  readFileSync,
  rmSync,
  writeFileSync,
} from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { expect, it } from 'vitest';

const DEPLOY = fileURLToPath(new URL('../deploy.sh', import.meta.url));
const STUB = fileURLToPath(new URL('../test/aws-stub.sh', import.meta.url));
const CHANGES = /create-|update-|add-permission|attach-|put-/;

function deploy(args) {
  const dir = mkdtempSync(join(tmpdir(), 'relay-deploy-args-'));
  for (const name of ['bin', 'state', 'tmp']) mkdirSync(join(dir, name));
  copyFileSync(STUB, join(dir, 'bin', 'aws'));
  writeFileSync(join(dir, 'bin', 'sleep'), '#!/usr/bin/env bash\n');
  for (const name of ['aws', 'sleep']) chmodSync(join(dir, 'bin', name), 0o755);
  const run = spawnSync('bash', [DEPLOY, ...args], {
    encoding: 'utf8',
    env: {
      PATH: `${join(dir, 'bin')}:/usr/bin:/bin`,
      HOME: dir,
      TMPDIR: join(dir, 'tmp'),
      STUB_STATE: join(dir, 'state'),
      AWS_PROFILE: 'from-env',
      RELAY_TOKEN: '5ca1ab1e'.repeat(8),
    },
  });
  const log = join(dir, 'state', 'argv.log');
  const calls = existsSync(log) ? readFileSync(log, 'utf8').split('\n').filter(Boolean) : [];
  rmSync(dir, { recursive: true, force: true });
  return { status: run.status, calls };
}

it('never calls AWS with another profile than the one passed as --profile', () => {
  const { calls } = deploy(['--profile', 'from-argument']);
  expect(calls.filter((call) => !call.startsWith('--profile from-argument '))).toEqual([]);
});

it.each([
  [['--dry-run']],
  [['--help']],
  [['unexpected']],
])('changes nothing in AWS when given %j', (args) => {
  const { calls } = deploy(args);
  expect(calls.filter((call) => CHANGES.test(call))).toEqual([]);
});
