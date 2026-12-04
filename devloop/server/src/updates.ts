// The update feed for the app's updater (F5.4; Tauri's updater plugin).
//
// The app asks GET /updates/<target>/<arch>/<current version>; the answer is
// 204 when it is up to date, or the newest stable release for its platform:
// version, notes, date, the package URL and its signature. The app checks the
// signature with the updater public key built into it, so this feed (or
// whoever hosts the files) cannot push a package we did not sign.
import { createHash, timingSafeEqual } from "node:crypto";
import type { Db } from "./db.js";

/** The installer names the release script uploads (the NSIS package, which the updater installs). */
export const RELEASE_FILE = /^PilotBlox_\d+\.\d+\.\d+_[a-z0-9]+-setup\.exe$/;
/** Installers kept on the server: the newest few (older apps update to the newest anyway). */
// The installer on the feed plus one just uploaded and not added yet: older
// files only take database space (the user keeps just the latest, 2026-12-04).
const KEEP_FILES = 2;

/** Whether the request carries the release token (compared in constant time). */
export function isReleaseToken(header: unknown, raw: string | undefined): boolean {
  // Spaces and line breaks around the token are not part of it (a value set through a pipe ends with one).
  const token = raw?.trim();
  if (!token || token.length < 32 || typeof header !== "string" || !header.startsWith("Bearer ")) return false;
  const a = createHash("sha256").update(header.slice(7).trim()).digest();
  const b = createHash("sha256").update(token).digest();
  return timingSafeEqual(a, b);
}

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

export type Release = { version: string; target: string; arch: string; url: string; signature: string; notes: string; mandatory?: boolean };

export function validateRelease(raw: Partial<Release>): Release | string {
  if (!raw.version || !SEMVER.test(raw.version)) return "version must be x.y.z";
  if (!raw.target || !["windows", "linux", "darwin"].includes(raw.target)) return "target must be windows, linux or darwin";
  if (!raw.arch || !/^[a-z0-9_]+$/.test(raw.arch)) return "arch is required (x86_64, aarch64...)";
  // https, or a local server under test.
  if (!raw.url || !(/^https:\/\/\S+$/.test(raw.url) || /^http:\/\/(127\.0\.0\.1|localhost)(:\d+)?\/\S+$/.test(raw.url))) return "url must be https";
  if (!raw.signature || raw.signature.length < 40) return "signature is required (the .sig file next to the package)";
  return { version: raw.version, target: raw.target, arch: raw.arch, url: raw.url, signature: raw.signature.trim(), notes: (raw.notes ?? "").slice(0, 4000), mandatory: raw.mandatory === true };
}

export class Updates {
  constructor(private readonly db: Db) {}

  async add(release: Release): Promise<void> {
    await this.db.query(
      `INSERT INTO app_releases (version, target, arch, url, signature, notes, mandatory) VALUES ($1, $2, $3, $4, $5, $6, $7)
       ON CONFLICT (version, target, arch, channel) DO UPDATE SET url = $4, signature = $5, notes = $6, mandatory = $7`,
      [release.version, release.target, release.arch, release.url, release.signature, release.notes, release.mandatory === true],
    );
    // Once it is on the feed, its installer is the only one kept.
    const file = /\/downloads\/([^/]+)$/.exec(release.url)?.[1];
    if (file && RELEASE_FILE.test(file)) await this.db.query("DELETE FROM app_release_files WHERE name <> $1", [file]);
  }

  /** Stores an installer (replacing one of the same name) and drops the oldest beyond the newest few. */
  async addFile(name: string, content: Buffer): Promise<{ name: string; size: number; sha256: string }> {
    if (!RELEASE_FILE.test(name)) throw new Error("not an installer name");
    const sha256 = createHash("sha256").update(content).digest("hex");
    await this.db.query(
      `INSERT INTO app_release_files (name, content, sha256, size) VALUES ($1, $2, $3, $4)
       ON CONFLICT (name) DO UPDATE SET content = $2, sha256 = $3, size = $4, created_at = now()`,
      [name, content, sha256, content.length],
    );
    await this.db.query(
      "DELETE FROM app_release_files WHERE name NOT IN (SELECT name FROM app_release_files ORDER BY created_at DESC LIMIT $1)",
      [KEEP_FILES],
    );
    return { name, size: content.length, sha256 };
  }

  async hasFile(name: string): Promise<boolean> {
    return (await this.db.query("SELECT 1 FROM app_release_files WHERE name = $1", [name])).length > 0;
  }

  async file(name: string): Promise<{ content: Buffer; sha256: string } | null> {
    if (!RELEASE_FILE.test(name)) return null;
    const [row] = await this.db.query<{ content: Buffer; sha256: string }>("SELECT content, sha256 FROM app_release_files WHERE name = $1", [name]);
    return row ?? null;
  }

  /** The download link of the newest release for a platform (the site's Download button). */
  async newestUrl(target: string, arch: string): Promise<string | null> {
    const rows = await this.db.query<{ version: string; url: string }>("SELECT version, url FROM app_releases WHERE target = $1 AND arch = $2 AND channel = 'stable'", [target, arch]);
    return rows.sort((a, b) => compareVersions(b.version, a.version) ?? 0)[0]?.url ?? null;
  }

  /** The newest release above `current` for the platform, if any. */
  async latest(target: string, arch: string, current: string) {
    if (!SEMVER.test(current)) return null;
    const rows = await this.db.query<{ version: string; url: string; signature: string; notes: string; published_at: Date; mandatory: boolean }>(
      "SELECT version, url, signature, notes, published_at, mandatory FROM app_releases WHERE target = $1 AND arch = $2 AND channel = 'stable'",
      [target, arch],
    );
    const newer = rows.filter((r) => (compareVersions(r.version, current) ?? 0) > 0).sort((a, b) => compareVersions(b.version, a.version) ?? 0);
    const newest = newer[0];
    if (!newest) return null;
    // Mandatory when any release between this app and the newest is: skipping it is not allowed.
    const mandatory = newer.some((r) => r.mandatory);
    return { version: newest.version, notes: newest.notes, pub_date: new Date(newest.published_at).toISOString(), url: newest.url, signature: newest.signature, mandatory };
  }
}
