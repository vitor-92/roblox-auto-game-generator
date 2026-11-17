#!/usr/bin/env node
// Roblox Open Cloud helper for HortiGang.
//   node scripts/cloud.mjs build                      -> rojo build to build/hortigang.rbxl
//   node scripts/cloud.mjs publish [saved|published]  -> build + upload the place
//   node scripts/cloud.mjs exec <file.luau> [--version N]  -> run a Luau script on a cloud server of the place
// The API key is read from ROBLOX_API_KEY (environment or .env) and never printed.
import { readFileSync, existsSync, mkdirSync } from 'node:fs';
import { execFileSync } from 'node:child_process';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const ROOT = join(dirname(fileURLToPath(import.meta.url)), '..');
const UNIVERSE_ID = '10776791858';
const PLACE_ID = '80997526112918';
const PLACE_FILE = join(ROOT, 'build', 'hortigang.rbxl');

function apiKey() {
  if (process.env.ROBLOX_API_KEY) return process.env.ROBLOX_API_KEY.trim();
  // The game's own .env wins; otherwise the repository's .env (two levels up).
  const env = [join(ROOT, '.env'), join(ROOT, '..', '..', '.env')].find((path) => existsSync(path));
  if (env) {
    for (const line of readFileSync(env, 'utf8').split(/\r?\n/)) {
      const m = line.match(/^\s*ROBLOX_API_KEY\s*=\s*(.*)$/);
      if (m) return m[1].trim().replace(/^["']|["']$/g, '');
    }
  }
  throw new Error('ROBLOX_API_KEY not set (environment or .env)');
}

async function request(method, url, { body, contentType = 'application/json', retries = 3 } = {}) {
  for (let attempt = 0; ; attempt++) {
    const res = await fetch(url, {
      method,
      headers: { 'x-api-key': apiKey(), ...(body ? { 'content-type': contentType } : {}) },
      body,
    });
    const text = await res.text();
    if (res.ok) return text ? JSON.parse(text) : {};
    const transient = res.status === 409 || res.status === 429 || res.status >= 500;
    if (!transient || attempt >= retries) throw new Error(`${method} ${url} -> ${res.status}: ${text}`);
    const wait = [5, 15, 45][attempt] * 1000;
    console.error(`transient ${res.status}, retrying in ${wait / 1000}s`);
    await new Promise((r) => setTimeout(r, wait));
  }
}

function build() {
  mkdirSync(join(ROOT, 'build'), { recursive: true });
  execFileSync('rojo', ['build', ROOT, '-o', PLACE_FILE], { stdio: 'inherit' });
}

async function publish(versionType = 'saved') {
  build();
  const url = `https://apis.roblox.com/universes/v1/${UNIVERSE_ID}/places/${PLACE_ID}/versions?versionType=${versionType === 'published' ? 'Published' : 'Saved'}`;
  const res = await request('POST', url, { body: readFileSync(PLACE_FILE), contentType: 'application/octet-stream' });
  console.log(`published (${versionType}) version ${res.versionNumber}`);
  return res.versionNumber;
}

async function exec(file, version) {
  const script = readFileSync(file, 'utf8');
  const base = `https://apis.roblox.com/cloud/v2/universes/${UNIVERSE_ID}/places/${PLACE_ID}`;
  const url = version ? `${base}/versions/${version}/luau-execution-session-tasks` : `${base}/luau-execution-session-tasks`;
  const task = await request('POST', url, { body: JSON.stringify({ script, timeout: '300s' }) });
  const path = task.path;
  let state = task;
  while (!['COMPLETE', 'FAILED', 'CANCELLED'].includes(state.state)) {
    await new Promise((r) => setTimeout(r, 3000));
    state = await request('GET', `https://apis.roblox.com/cloud/v2/${path}`);
  }
  try {
    const logs = await request('GET', `https://apis.roblox.com/cloud/v2/${path}/logs?view=STRUCTURED`);
    for (const chunk of logs.luauExecutionSessionTaskLogs ?? []) {
      for (const m of chunk.structuredMessages ?? []) console.log(`[${m.messageType}] ${m.message}`);
      for (const m of chunk.messages ?? []) console.log(m);
    }
  } catch (e) {
    console.error('could not read logs:', e.message);
  }
  console.log(`state: ${state.state}`);
  if (state.error) console.log('error:', JSON.stringify(state.error));
  if (state.output) console.log('output:', JSON.stringify(state.output.results));
  if (state.state !== 'COMPLETE') process.exitCode = 1;
}

const [cmd, ...args] = process.argv.slice(2);
if (cmd === 'build') build();
else if (cmd === 'publish') await publish(args[0]);
else if (cmd === 'exec') {
  const vi = args.indexOf('--version');
  await exec(args[0], vi >= 0 ? args[vi + 1] : undefined);
} else {
  console.log('usage: node scripts/cloud.mjs build | publish [saved|published] | exec <file.luau> [--version N]');
  process.exitCode = 1;
}
