// The update feed for the app's updater (F5.4; Tauri's updater plugin).
//
// The app asks GET /updates/<target>/<arch>/<current version>; the answer is
// 204 when it is up to date, or the newest stable release for its platform:
// version, notes, date, the package URL and its signature. The app checks the
// signature with the updater public key built into it, so this feed (or
// whoever hosts the files) cannot push a package we did not sign.
import type { Db } from "./db.js";

const SEMVER = /^(\d+)\.(\d+)\.(\d+)$/;

/** Compares x.y.z versions; null when either is not one. */
export function compareVersions(a: string, b: string): number | null {
  const x = SEMVER.exec(a);
  const y = SEMVER.exec(b);
  if (!x || !y) return null;
  for (let i = 1; i <= 3; i++) {
    const d = Number(x[i]) - Number(y[i]);
    if (d !== 0) return Math.sign(d);
  }
  return 0;
}

export type Release = { version: string; target: string; arch: string; url: string; signature: string; notes: string };

export function validateRelease(raw: Partial<Release>): Release | string {
  if (!raw.version || !SEMVER.test(raw.version)) return "version must be x.y.z";
  if (!raw.target || !["windows", "linux", "darwin"].includes(raw.target)) return "target must be windows, linux or darwin";
  if (!raw.arch || !/^[a-z0-9_]+$/.test(raw.arch)) return "arch is required (x86_64, aarch64...)";
  if (!raw.url || !/^https:\/\/\S+$/.test(raw.url)) return "url must be https";
  if (!raw.signature || raw.signature.length < 40) return "signature is required (the .sig file next to the package)";
  return { version: raw.version, target: raw.target, arch: raw.arch, url: raw.url, signature: raw.signature.trim(), notes: (raw.notes ?? "").slice(0, 4000) };
}

export class Updates {
  constructor(private readonly db: Db) {}

  async add(release: Release): Promise<void> {
    await this.db.query(
      `INSERT INTO app_releases (version, target, arch, url, signature, notes) VALUES ($1, $2, $3, $4, $5, $6)
       ON CONFLICT (version, target, arch, channel) DO UPDATE SET url = $4, signature = $5, notes = $6`,
      [release.version, release.target, release.arch, release.url, release.signature, release.notes],
    );
  }

  /** The newest release above `current` for the platform, if any. */
  async latest(target: string, arch: string, current: string) {
    if (!SEMVER.test(current)) return null;
    const rows = await this.db.query<{ version: string; url: string; signature: string; notes: string; published_at: Date }>(
      "SELECT version, url, signature, notes, published_at FROM app_releases WHERE target = $1 AND arch = $2 AND channel = 'stable'",
      [target, arch],
    );
    const newest = rows.filter((r) => (compareVersions(r.version, current) ?? 0) > 0).sort((a, b) => compareVersions(b.version, a.version) ?? 0)[0];
    if (!newest) return null;
    return { version: newest.version, notes: newest.notes, pub_date: new Date(newest.published_at).toISOString(), url: newest.url, signature: newest.signature };
  }
}
