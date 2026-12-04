import { createServer, type Server } from "node:http";
import type { AddressInfo } from "node:net";
import { afterEach, describe, expect, it } from "vitest";
import { migrate, type Db } from "./db.js";
import { app } from "./http.js";
import { testDb } from "./testdb.js";
import { compareVersions, isReleaseToken, Updates, validateRelease } from "./updates.js";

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
    // No release is mandatory yet.
    expect(await (await fetch(`${base}/updates/windows/x86_64/0.1.0`)).json()).toMatchObject({ mandatory: false });
  });

  it("the release script uploads the installer, adds the release, and a mandatory one binds every app below it", async () => {
    db = await testDb();
    await migrate(db);
    const token = "r".repeat(40);
    server = createServer(app({ version: "t", db, auth: null, releaseToken: token }));
    await new Promise<void>((done) => server!.listen(0, "127.0.0.1", done));
    const base = `http://127.0.0.1:${(server.address() as AddressInfo).port}`;
    const exe = Buffer.concat([Buffer.from("MZ"), Buffer.alloc(4096, 7)]);
    const put = (name: string, auth: string, body: Buffer = exe) => fetch(`${base}/releases/files/${name}`, { method: "PUT", headers: { authorization: auth }, body });
    const add = (body: object, auth = `Bearer ${token}`) => fetch(`${base}/releases`, { method: "POST", headers: { authorization: auth, "content-type": "application/json" }, body: JSON.stringify(body) });

    // Only with the token, only installers.
    expect((await put("PilotBlox_0.2.0_x64-setup.exe", "Bearer wrong")).status).toBe(401);
    expect((await put("evil.exe", `Bearer ${token}`)).status).toBe(400);
    expect((await put("PilotBlox_0.2.0_x64-setup.exe", `Bearer ${token}`, Buffer.alloc(4096))).status).toBe(400);
    expect((await add({ version: "0.2.0", target: "windows", arch: "x86_64", file: "PilotBlox_0.2.0_x64-setup.exe", signature: SIG })).status).toBe(400);

    for (const [version, mandatory] of [["0.2.0", true], ["0.3.0", false]] as const) {
      const name = `PilotBlox_${version}_x64-setup.exe`;
      expect((await put(name, `Bearer ${token}`)).status).toBe(200);
      const added = await add({ version, target: "windows", arch: "x86_64", file: name, signature: SIG, notes: `v${version}`, mandatory });
      expect(added.status).toBe(200);
      expect(((await added.json()) as { url: string }).url).toBe(`${base}/downloads/${name}`);
    }
    // Only the installer of the release on the feed is kept.
    expect((await fetch(`${base}/downloads/PilotBlox_0.2.0_x64-setup.exe`)).status).toBe(404);
    const download = await fetch(`${base}/downloads/PilotBlox_0.3.0_x64-setup.exe`);
    expect(download.status).toBe(200);
    expect(Buffer.from(await download.arrayBuffer()).equals(exe)).toBe(true);
    expect((await fetch(`${base}/downloads/nope.exe`)).status).toBe(404);
    const head = await fetch(`${base}/downloads/PilotBlox_0.3.0_x64-setup.exe`, { method: "HEAD" });
    expect([head.status, head.headers.get("content-length")]).toEqual([200, String(exe.length)]);
    const latest = await fetch(`${base}/downloads/latest/windows`, { redirect: "manual" });
    expect(latest.headers.get("location")).toBe(`${base}/downloads/PilotBlox_0.3.0_x64-setup.exe`);

    // 0.1.x must pass 0.2.0 (mandatory): the newest is offered as mandatory; from 0.2.0 on it is optional.
    expect(await (await fetch(`${base}/updates/windows/x86_64/0.1.9`)).json()).toMatchObject({ version: "0.3.0", mandatory: true });
    expect(await (await fetch(`${base}/updates/windows/x86_64/0.2.0`)).json()).toMatchObject({ version: "0.3.0", mandatory: false });
  });

  it("checks the release token in constant time and refuses short ones", () => {
    expect(isReleaseToken(`Bearer ${"a".repeat(40)}`, "a".repeat(40))).toBe(true);
    expect(isReleaseToken(`Bearer ${"a".repeat(40)}`, "b".repeat(40))).toBe(false);
    expect(isReleaseToken("Bearer short", "short")).toBe(false);
    expect(isReleaseToken(undefined, "a".repeat(40))).toBe(false);
    // A value set through a pipe keeps its line break; it is still the same token.
    expect(isReleaseToken(`Bearer ${"a".repeat(40)}`, `${"a".repeat(40)}
`)).toBe(true);
  });
});
