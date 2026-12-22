import { spawnSync } from 'node:child_process';
import {
  chmodSync,
  copyFileSync,
  existsSync,
  mkdirSync,
  mkdtempSync,
  readdirSync,
  readFileSync,
  rmSync,
  writeFileSync,
} from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { afterEach, beforeEach, describe, expect, it } from 'vitest';

const DEPLOY = fileURLToPath(new URL('../deploy.sh', import.meta.url));
const STUB = fileURLToPath(new URL('../test/aws-stub.sh', import.meta.url));
const TOKEN = '5ca1ab1e'.repeat(8);

let dir;

beforeEach(() => {
  dir = mkdtempSync(join(tmpdir(), 'relay-deploy-'));
  for (const name of ['bin', 'state', 'tmp']) mkdirSync(join(dir, name));
  copyFileSync(STUB, join(dir, 'bin', 'aws'));
  writeFileSync(join(dir, 'bin', 'sleep'), '#!/usr/bin/env bash\n');
  for (const name of ['aws', 'sleep']) chmodSync(join(dir, 'bin', name), 0o755);
});

afterEach(() => rmSync(dir, { recursive: true, force: true }));

function calls() {
  const log = join(dir, 'state', 'argv.log');
  return existsSync(log) ? readFileSync(log, 'utf8').split('\n').filter(Boolean) : [];
}

function deploy(env = {}, args = []) {
  const before = calls().length;
  const merged = { AWS_PROFILE: 'deployer', RELAY_TOKEN: TOKEN, ...env };
  const result = spawnSync('bash', [DEPLOY, ...args], {
    encoding: 'utf8',
    env: {
      PATH: `${join(dir, 'bin')}:/usr/bin:/bin`,
      HOME: dir,
      TMPDIR: join(dir, 'tmp'),
      STUB_STATE: join(dir, 'state'),
      ...Object.fromEntries(Object.entries(merged).filter(([, value]) => value !== undefined)),
    },
  });
  return { ...result, calls: calls().slice(before) };
}

describe('deploy.sh against a stub AWS CLI', () => {
  it('creates the role, function, URL, both permissions and the log group, then prints the URL', () => {
    const run = deploy();
    expect(run.status).toBe(0);
    expect(run.stdout).toContain('Function URL: https://stub.relay.example.test\n');
    expect(
      run.calls.every((call) => call.startsWith('--profile deployer --region us-east-1 ')),
    ).toBe(true);
    const permissions = run.calls.filter((call) => call.includes(' add-permission '));
    expect(permissions).toHaveLength(2);
    expect(permissions[0]).toContain('--action lambda:InvokeFunctionUrl');
    expect(permissions[0]).toContain('--function-url-auth-type NONE');
    expect(permissions[1]).toContain('--action lambda:InvokeFunction ');
    expect(permissions[1]).toContain('--invoked-via-function-url');
    expect(
      run.calls.some(
        (call) => call.includes('create-function-url-config') && call.includes('--auth-type NONE'),
      ),
    ).toBe(true);
    expect(
      run.calls.some(
        (call) => call.includes('put-retention-policy') && call.includes('--retention-in-days 7'),
      ),
    ).toBe(true);
  });

  it('updates code and configuration on a second run and creates nothing twice', () => {
    expect(deploy().status).toBe(0);
    const again = deploy();
    expect(again.status).toBe(0);
    expect(again.calls.filter((call) => /create-|add-permission/.test(call))).toEqual([]);
    expect(again.calls.some((call) => call.includes('update-function-code'))).toBe(true);
    expect(again.calls.some((call) => call.includes('update-function-configuration'))).toBe(true);
  });

  it('caps the function at 5 concurrent runs on every deploy', () => {
    for (const run of [deploy(), deploy()]) {
      expect(run.status).toBe(0);
      const caps = run.calls.filter((call) => call.includes(' put-function-concurrency '));
      expect(caps).toHaveLength(1);
      expect(caps[0]).toContain('--function-name mirador-feed-relay');
      expect(caps[0]).toContain('--reserved-concurrent-executions 5');
    }
  });

  it('skips the cap with a warning when the account limit leaves no room for it', () => {
    writeFileSync(join(dir, 'state', 'account-limit'), '10');
    const run = deploy();
    expect(run.status).toBe(0);
    expect(run.calls.some((call) => call.includes('put-function-concurrency'))).toBe(false);
    expect(run.stderr).toContain(
      'the account allows 10 concurrent Lambda runs, too few to reserve 5 for mirador-feed-relay; ask AWS to raise the limit and deploy again',
    );
    expect(run.stdout).toMatch(/^Function URL: https:\/\/\S+$/m);
  });

  it('keeps the token out of arguments and output, and removes its work directory', () => {
    const runs = [deploy(), deploy()];
    for (const run of runs) {
      const shown = `${run.calls.join('\n')}\n${run.stdout}\n${run.stderr}`;
      expect(shown).not.toContain(TOKEN);
      expect(shown).not.toContain('STUB-SECRET-OUTPUT');
    }
    expect(readdirSync(join(dir, 'tmp'))).toEqual([]);
  });

  it.each([
    ['a missing token', { RELAY_TOKEN: undefined }],
    ['an empty token', { RELAY_TOKEN: '' }],
    ['a 31 character token', { RELAY_TOKEN: TOKEN.slice(0, 31) }],
    ['a token that is not hex', { RELAY_TOKEN: 'g'.repeat(32) }],
    ['a token holding a quote', { RELAY_TOKEN: `${TOKEN}"` }],
    ['a missing profile', { AWS_PROFILE: undefined }],
  ])('refuses %s before calling AWS', (_, env) => {
    const run = deploy(env);
    expect(run.status).toBe(1);
    expect(run.calls).toEqual([]);
    expect(run.stderr).not.toContain(TOKEN);
  });
});
