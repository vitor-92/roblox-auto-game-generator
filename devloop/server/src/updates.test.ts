import { createServer, type Server } from "node:http";
import type { AddressInfo } from "node:net";
import { afterEach, describe, expect, it } from "vitest";
import { migrate, type Db } from "./db.js";
import { app } from "./http.js";
import { testDb } from "./testdb.js";
import { compareVersions, Updates, validateRelease } from "./updates.js";

let db: Db | undefined;
let server: Server | undefined;
afterEach(async () => {
  if (server) await new Promise((done) => server!.close(done));
  if (db) await db.close();
  server = undefined;
  db = undefined;
});

const SIG = "dW50cnVzdGVkIGNvbW1lbnQ6IHNpZ25hdHVyZSBmcm9tIHRhdXJpIHNlY3JldCBrZXkK";

describe("update feed (F5.4)", () => {
  it("compares versions and checks a release", () => {
    expect(compareVersions("0.10.0", "0.9.9")).toBe(1);
    expect(compareVersions("1.0.0", "1.0.0")).toBe(0);
    expect(compareVersions("0.2.0", "0.10.0")).toBe(-1);
    expect(compareVersions("1.0", "1.0.0")).toBeNull();
    expect(validateRelease({ version: "0.2.0", target: "windows", arch: "x86_64", url: "http://x.test/a.exe", signature: SIG })).toMatch(/https/);
    expect(validateRelease({ version: "0.2", target: "windows", arch: "x86_64", url: "https://x.test/a.exe", signature: SIG })).toMatch(/x.y.z/);
    expect(validateRelease({ version: "0.2.0", target: "windows", arch: "x86_64", url: "https://x.test/a.exe", signature: "short" })).toMatch(/signature/);
  });

  it("answers 204 when up to date and the newest release for the platform otherwise", async () => {
    db = await testDb();
    await migrate(db);
    const updates = new Updates(db);
    for (const [version, target] of [["0.2.0", "windows"], ["0.10.0", "windows"], ["0.3.0", "linux"]] as const) {
      await updates.add({ version, target, arch: "x86_64", url: `https://downloads.devloop.test/${version}/${target}`, signature: SIG, notes: `v${version}` });
    }
    server = createServer(app({ version: "t", db, auth: null }));
    await new Promise<void>((done) => server!.listen(0, "127.0.0.1", done));
    const base = `http://127.0.0.1:${(server.address() as AddressInfo).port}`;
    const win = await fetch(`${base}/updates/windows/x86_64/0.1.0`);
    expect(win.status).toBe(200);
    expect(await win.json()).toMatchObject({ version: "0.10.0", notes: "v0.10.0", url: "https://downloads.devloop.test/0.10.0/windows", signature: SIG });
    expect((await fetch(`${base}/updates/windows/x86_64/0.10.0`)).status).toBe(204);
    expect((await fetch(`${base}/updates/linux/aarch64/0.1.0`)).status).toBe(204);
    expect(((await (await fetch(`${base}/updates/linux/x86_64/0.2.5`)).json()) as { version: string }).version).toBe("0.3.0");
    expect((await fetch(`${base}/updates/windows/x86_64/latest`)).status).not.toBe(200);
  });
});
