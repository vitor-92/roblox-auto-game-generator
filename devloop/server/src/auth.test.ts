import { createServer, type Server } from "node:http";
import type { AddressInfo } from "node:net";
import { afterEach, beforeEach, describe, expect, it } from "vitest";
import { readFileSync } from "node:fs";
import { join } from "node:path";
import { Auth, MAX_DEVICES, TERMS_VERSION } from "./auth.js";
import { migrate, type Db } from "./db.js";
import { app } from "./http.js";
import { testDb } from "./testdb.js";

const SECRET = "test-secret-0123456789-0123456789-abcdef";

let db: Db;
let server: Server;
let base: string;
let now: Date;
let outbox: { email: string; code: string }[];

beforeEach(async () => {
  db = await testDb();
  await migrate(db);
  now = new Date("2026-11-20T10:00:00Z");
  outbox = [];
  const auth = new Auth(db, SECRET, async (email, code) => void outbox.push({ email, code }), () => now);
  server = createServer(app({ version: "test", db, auth }));
  await new Promise<void>((done) => server.listen(0, "127.0.0.1", done));
  base = `http://127.0.0.1:${(server.address() as AddressInfo).port}`;
});

afterEach(async () => {
  await new Promise((done) => server.close(done));
  await db.close();
});

async function call(method: string, path: string, body?: unknown, token?: string) {
  const res = await fetch(base + path, {
    method,
    headers: { "content-type": "application/json", ...(token ? { authorization: `Bearer ${token}` } : {}) },
    body: body === undefined ? undefined : JSON.stringify(body),
  });
  return { status: res.status, body: (await res.json()) as Record<string, any> };
}

async function signIn(email: string, deviceName = "PC", machineHash?: string, install?: string) {
  expect((await call("POST", "/auth/start", { email })).status).toBe(202);
  const code = outbox.at(-1)!.code;
  return call("POST", "/auth/verify", { email, code, deviceName, acceptTerms: true, ...(machineHash ? { machine: machineHash } : {}), ...(install ? { install } : {}) });
}

describe("accounts", () => {
  it("signs in with an e-mail code, creating the account once", async () => {
    const first = await signIn(" Ana@Example.com ");
    expect(first.status).toBe(200);
    expect(outbox[0].email).toBe("ana@example.com");
    const me = await call("GET", "/me", undefined, first.body.accessToken);
    expect(me.body).toMatchObject({ email: "ana@example.com", deviceId: first.body.deviceId });
    expect(me.body.devices).toHaveLength(1);

    const second = await signIn("ana@example.com", "Laptop");
    expect(second.status).toBe(200);
    const accounts = await db.query<{ n: number }>("SELECT count(*)::int AS n FROM accounts");
    expect(accounts[0].n).toBe(1);
  });

  it("a new account must accept the terms; the code is not spent by the refusal", async () => {
    await call("POST", "/auth/start", { email: "t@b.co" });
    const code = outbox.at(-1)!.code;
    // A wrong code answers "wrong code", not "terms": who has an account stays private.
    const wrong = code === "000000" ? "111111" : "000000";
    expect((await call("POST", "/auth/verify", { email: "t@b.co", code: wrong, deviceName: "PC" })).body.error).toBe("invalid_code");
    expect(await call("POST", "/auth/verify", { email: "t@b.co", code, deviceName: "PC" })).toMatchObject({ status: 400, body: { error: "terms_required" } });
    expect(await db.query("SELECT 1 FROM accounts WHERE email = 't@b.co'")).toHaveLength(0);
    const ok = await call("POST", "/auth/verify", { email: "t@b.co", code, deviceName: "PC", acceptTerms: true });
    expect(ok.status).toBe(200);
    const [row] = await db.query<{ terms_version: string; terms_accepted_at: Date }>("SELECT terms_version, terms_accepted_at FROM accounts WHERE email = 't@b.co'");
    expect(row.terms_version).toBe(TERMS_VERSION);
    expect(row.terms_accepted_at).toBeTruthy();
    const me = await call("GET", "/me", undefined, ok.body.accessToken);
    expect(me.body).toMatchObject({ termsVersion: TERMS_VERSION, termsCurrent: TERMS_VERSION });
    // An existing account signs in again without accepting again.
    await call("POST", "/auth/start", { email: "t@b.co" });
    expect((await call("POST", "/auth/verify", { email: "t@b.co", code: outbox.at(-1)!.code, deviceName: "Laptop" })).status).toBe(200);
  });

  it("the server's terms version is the site's", () => {
    const legal = readFileSync(join(import.meta.dirname, "../../site/src/legal.ts"), "utf8");
    expect(legal).toContain(`export const LEGAL_VERSION = "${TERMS_VERSION}";`);
  });

  it("refuses wrong, reused, expired and brute-forced codes", async () => {
    await call("POST", "/auth/start", { email: "a@b.co" });
    const code = outbox[0].code;
    const wrong = code === "000000" ? "111111" : "000000";
    expect((await call("POST", "/auth/verify", { email: "a@b.co", code: wrong, deviceName: "PC", acceptTerms: true })).status).toBe(401);
    expect((await call("POST", "/auth/verify", { email: "a@b.co", code, deviceName: "PC", acceptTerms: true })).status).toBe(200);
    expect((await call("POST", "/auth/verify", { email: "a@b.co", code, deviceName: "PC", acceptTerms: true })).status).toBe(401);

    await call("POST", "/auth/start", { email: "a@b.co" });
    now = new Date(now.getTime() + 11 * 60_000);
    expect((await call("POST", "/auth/verify", { email: "a@b.co", code: outbox.at(-1)!.code, deviceName: "PC", acceptTerms: true })).status).toBe(401);

    await call("POST", "/auth/start", { email: "a@b.co" });
    const fresh = outbox.at(-1)!.code;
    for (let i = 0; i < 5; i++) await call("POST", "/auth/verify", { email: "a@b.co", code: fresh === "123456" ? "654321" : "123456", deviceName: "PC", acceptTerms: true });
    expect((await call("POST", "/auth/verify", { email: "a@b.co", code: fresh, deviceName: "PC", acceptTerms: true })).status).toBe(401);
  });

  it("limits codes per hour and checks input", async () => {
    for (let i = 0; i < 5; i++) expect((await call("POST", "/auth/start", { email: "x@y.io" })).status).toBe(202);
    expect((await call("POST", "/auth/start", { email: "x@y.io" })).body.error).toBe("too_many_codes");
    expect((await call("POST", "/auth/start", { email: "not-an-email" })).status).toBe(400);
    const raw = await fetch(base + "/auth/start", { method: "POST", body: "{nope" });
    expect(raw.status).toBe(400);
    const big = await fetch(base + "/auth/start", { method: "POST", body: JSON.stringify({ email: "a".repeat(20000) }) });
    expect(big.status).toBe(413);
  });

  it(`allows ${MAX_DEVICES} devices, then asks to remove one`, async () => {
    const devices = [];
    for (let i = 0; i < MAX_DEVICES; i++) devices.push((await signIn("d@e.fg", `PC ${i}`)).body);
    const fourth = await signIn("d@e.fg", "PC 4");
    expect(fourth).toMatchObject({ status: 409, body: { error: "device_limit" } });

    expect((await call("DELETE", `/devices/${devices[0].deviceId}`, undefined, devices[1].accessToken)).status).toBe(200);
    expect((await call("GET", "/me", undefined, devices[0].accessToken)).status).toBe(401);
    expect((await signIn("d@e.fg", "PC 4")).status).toBe(200);
  });

  it("signing in again with the same app on the same computer keeps its device", async () => {
    const machine = "a".repeat(64);
    const install = "c".repeat(64);
    const first = (await signIn("same@pc.io", "PC", machine, install)).body;
    const again = (await signIn("same@pc.io", "PC renamed", machine, install)).body;
    expect(again.deviceId).toBe(first.deviceId);
    expect(again.replaced).toBeUndefined();
    // The old session ends at once: its refresh token and its access token.
    expect((await call("POST", "/auth/refresh", { deviceId: first.deviceId, refreshToken: first.refreshToken })).status).toBe(401);
    expect((await call("GET", "/me", undefined, first.accessToken)).status).toBe(401);
    // Another install on the same machine (another OS user, a cloned VM) is another device.
    const other = (await signIn("same@pc.io", "Other user", machine, "d".repeat(64))).body;
    expect(other.deviceId).not.toBe(first.deviceId);
    expect((await call("DELETE", `/devices/${other.deviceId}`, undefined, again.accessToken)).status).toBe(200);
    const me = await call("GET", "/me", undefined, again.accessToken);
    expect(me.body.devices.filter((d: { kind?: string }) => d.kind !== "web")).toHaveLength(1);
    expect(me.body.devices[0].name).toBe("PC renamed");
    // Another computer is another device, and an app that sends no install id never reuses one.
    expect((await signIn("same@pc.io", "Laptop", "b".repeat(64), install)).body.deviceId).not.toBe(first.deviceId);
    expect((await signIn("same@pc.io", "Old app", machine)).body.deviceId).not.toBe(first.deviceId);
  });

  it("refresh rotates the token; logout and expiry end access", async () => {
    const signed = (await signIn("r@s.tu")).body;
    const renewed = await call("POST", "/auth/refresh", { deviceId: signed.deviceId, refreshToken: signed.refreshToken });
    expect(renewed.status).toBe(200);
    expect(renewed.body.refreshToken).not.toBe(signed.refreshToken);
    // The answer with the new token was lost: the previous one still works for a few minutes, and rotates again.
    const lost = await call("POST", "/auth/refresh", { deviceId: signed.deviceId, refreshToken: signed.refreshToken });
    expect(lost.status).toBe(200);
    // Two rotations back is refused, and so is the previous one once the grace is over.
    expect((await call("POST", "/auth/refresh", { deviceId: signed.deviceId, refreshToken: signed.refreshToken })).status).toBe(401);
    const later = await call("POST", "/auth/refresh", { deviceId: signed.deviceId, refreshToken: lost.body.refreshToken });
    now = new Date(now.getTime() + 6 * 60_000);
    expect((await call("POST", "/auth/refresh", { deviceId: signed.deviceId, refreshToken: lost.body.refreshToken })).status).toBe(401);
    const renewedNow = later;

    now = new Date(now.getTime() + 16 * 60_000);
    expect((await call("GET", "/me", undefined, renewed.body.accessToken)).body.message).toBe("session expired");
    const again = await call("POST", "/auth/refresh", { deviceId: signed.deviceId, refreshToken: renewedNow.body.refreshToken });
    expect((await call("POST", "/auth/logout", undefined, again.body.accessToken)).status).toBe(200);
    expect((await call("GET", "/me", undefined, again.body.accessToken)).status).toBe(401);
    expect((await call("POST", "/auth/refresh", { deviceId: signed.deviceId, refreshToken: again.body.refreshToken })).status).toBe(401);
  });

  it("rejects tampered tokens and other accounts' devices", async () => {
    const a = (await signIn("a@a.aa")).body;
    const b = (await signIn("b@b.bb")).body;
    const [payload, sig] = a.accessToken.split(".");
    const forged = Buffer.from(JSON.stringify({ a: "x", d: a.deviceId, e: 9e9 })).toString("base64url");
    expect((await call("GET", "/me", undefined, `${forged}.${sig}`)).status).toBe(401);
    expect((await call("GET", "/me", undefined, `${payload}.${sig}x`)).status).toBe(401);
    expect((await call("GET", "/me")).status).toBe(401);
    expect((await call("DELETE", `/devices/${b.deviceId}`, undefined, a.accessToken)).status).toBe(404);
    const stored = await db.query<{ refresh_hash: string }>("SELECT refresh_hash FROM devices");
    expect(stored.every((d) => d.refresh_hash !== a.refreshToken && d.refresh_hash !== b.refreshToken)).toBe(true);
  });
});
