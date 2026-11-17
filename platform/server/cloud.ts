// Reads a game's metrics DataStore (<gameKey>_metrics_v1, keys "<day>/<shard>")
// through Open Cloud. The API key comes from ROBLOX_API_KEY (environment or
// the repo's .env) and never leaves this process.

import { existsSync, mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { config as loadEnv } from "dotenv";
import type { DayMetrics, Slot } from "../shared/types.js";
import { addShard, dayKey, dayMetrics, emptyDay, type RawDay, shiftDay } from "./metrics.js";
import { ROOT } from "./repo.js";

loadEnv({ path: join(ROOT, ".env") });

const API = "https://apis.roblox.com/datastores/v1/universes";
const CONCURRENCY = 6;

function apiKey(): string {
  const key = process.env.ROBLOX_API_KEY;
  if (!key) throw new Error("ROBLOX_API_KEY is not set (environment or .env)");
  return key;
}

async function cloudGet(url: string): Promise<unknown | null> {
  for (let attempt = 0; attempt < 3; attempt++) {
    const response = await fetch(url, { headers: { "x-api-key": apiKey() } });
    if (response.status === 404) return null;
    if (response.status === 429 || response.status >= 500) {
      await new Promise((done) => setTimeout(done, 1000 * (attempt + 1)));
      continue;
    }
    if (!response.ok) throw new Error(`Open Cloud ${response.status}: ${(await response.text()).slice(0, 200)}`);
    return response.json();
  }
  throw new Error("Open Cloud kept failing (rate limit or server error)");
}

async function listKeys(universe: number, store: string, prefix: string): Promise<string[]> {
  const keys: string[] = [];
  let cursor: string | undefined;
  do {
    const params = new URLSearchParams({ datastoreName: store, prefix, limit: "100" });
    if (cursor) params.set("cursor", cursor);
    const page = (await cloudGet(`${API}/${universe}/standard-datastores/datastore/entries?${params}`)) as {
      keys?: { key: string }[];
      nextPageCursor?: string;
    } | null;
    if (!page) break;
    for (const item of page.keys ?? []) keys.push(item.key);
    cursor = page.nextPageCursor || undefined;
  } while (cursor);
  return keys;
}

async function getEntry(universe: number, store: string, key: string): Promise<Partial<RawDay> | null> {
  const params = new URLSearchParams({ datastoreName: store, entryKey: key });
  return (await cloudGet(`${API}/${universe}/standard-datastores/datastore/entries/entry?${params}`)) as Partial<RawDay> | null;
}

async function pool<T>(items: T[], worker: (item: T) => Promise<void>): Promise<void> {
  const queue = [...items];
  await Promise.all(
    Array.from({ length: Math.min(CONCURRENCY, queue.length) }, async () => {
      while (queue.length > 0) await worker(queue.shift() as T);
    }),
  );
}

// Finished days never change, so they are cached on disk. Today and
// yesterday are always read fresh: game servers flush counters late. Snapshots also give history beyond the DataStore's lifetime.
function snapshotPath(slot: string, day: string): string {
  return join(ROOT, "portfolio", "metrics", slot, `${day}.json`);
}

async function readRawDay(slot: Slot, day: string, today: string): Promise<RawDay> {
  const path = snapshotPath(slot.slot, day);
  const settled = day < shiftDay(today, -1);
  if (settled && existsSync(path)) return JSON.parse(readFileSync(path, "utf8")) as RawDay;
  const store = `${slot.gameKey}_metrics_v1`;
  const raw = emptyDay();
  const keys = await listKeys(slot.universeId, store, `${day}/`);
  await pool(keys, async (key) => {
    const shard = await getEntry(slot.universeId, store, key);
    if (shard) addShard(raw, shard);
  });
  if (settled) {
    mkdirSync(join(ROOT, "portfolio", "metrics", slot.slot), { recursive: true });
    writeFileSync(path, JSON.stringify(raw, null, 2) + "\n");
  }
  return raw;
}

// Daily reports for the last `days` days, newest first.
export async function readMetrics(slot: Slot, days: number): Promise<DayMetrics[]> {
  if (!slot.gameKey) return [];
  const today = dayKey(new Date());
  const wanted = Array.from({ length: days + 7 }, (_, offset) => shiftDay(today, -offset));
  const raw = new Map<string, RawDay>();
  for (const day of wanted) raw.set(day, await readRawDay(slot, day, today));
  return wanted.slice(0, days).map((day) => dayMetrics(day, raw));
}
