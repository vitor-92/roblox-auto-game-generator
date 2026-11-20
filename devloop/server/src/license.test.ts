import { createServer, type Server } from "node:http";
import type { AddressInfo } from "node:net";
import { afterEach, describe, expect, it } from "vitest";
import { Auth } from "./auth.js";
import { Billing, priceMap } from "./billing.js";
import { migrate, type Db } from "./db.js";
import { app } from "./http.js";
import { keysFromSeed, LICENSE_DAYS, licenseKeys, Licenses, signLicense, verifyLicense, type LicensePayload } from "./license.js";
import { Entitlements } from "./plans.js";
import { testDb } from "./testdb.js";

let db: Db | undefined;
let server: Server | undefined;
afterEach(async () => {
  if (server) await new Promise((done) => server!.close(done));
  if (db) await db.close();
  server = undefined;
  db = undefined;
});

// The same vector is checked by the app's Rust code (app/src-tauri/src/license.rs).
const SEED = Buffer.alloc(32, 7);
const VECTOR_PAYLOAD: LicensePayload = {
  v: 1,
  acc: "11111111-1111-1111-1111-111111111111",
  dev: "22222222-2222-2222-2222-222222222222",
  mach: "a".repeat(64),
  plan: "creator",
  features: ["agent", "telemetry"],
  iat: 1_790_000_000,
  exp: 1_790_000_000 + 7 * 86_400,
};

const VECTOR_TOKEN =
  "eyJ2IjoxLCJhY2MiOiIxMTExMTExMS0xMTExLTExMTEtMTExMS0xMTExMTExMTExMTEiLCJkZXYiOiIyMjIyMjIyMi0yMjIyLTIyMjItMjIyMi0yMjIyMjIyMjIyMjIiLCJtYWNoIjoiYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYWFhYSIsInBsYW4iOiJjcmVhdG9yIiwiZmVhdHVyZXMiOlsiYWdlbnQiLCJ0ZWxlbWV0cnkiXSwiaWF0IjoxNzkwMDAwMDAwLCJleHAiOjE3OTA2MDQ4MDB9.C44LA7NY6R-weHJzLGJUn-K1OVEPSaDKAGlsnObuzSbO50fts3zI_LqYhyCYMrWCAKhcpua0KhqsopoB1iJtAw";

describe("license tokens", () => {
  it("signs with Ed25519 and refuses a changed payload or signature", () => {
    const keys = keysFromSeed(SEED);
    const token = signLicense(keys, VECTOR_PAYLOAD);
    expect(verifyLicense(keys, token)).toEqual(VECTOR_PAYLOAD);
    // Deterministic: the Rust test holds this exact token and public key.
    expect(keys.publicRaw.toString("base64")).toBe("6kpsY+KcUgq+9VB7Ey7F+ZVHdq6+vnuSQh7qaRRG0iw=");
    expect(token).toBe(VECTOR_TOKEN);
    const [body, signature] = token.split(".");
    const forged = Buffer.from(JSON.stringify({ ...VECTOR_PAYLOAD, plan: "studio" })).toString("base64url");
    expect(verifyLicense(keys, `${forged}.${signature}`)).toBeNull();
    expect(verifyLicense(keys, `${body}.${Buffer.alloc(64).toString("base64url")}`)).toBeNull();
    expect(verifyLicense(keysFromSeed(Buffer.alloc(32, 8)), token)).toBeNull();
    expect(verifyLicense(keys, `${token}.x`)).toBeNull();
    // Derived from the auth secret when no seed is set; stable.
    expect(licenseKeys(undefined, "secret-a")!.publicRaw).toEqual(licenseKeys(undefined, "secret-a")!.publicRaw);
    expect(licenseKeys(undefined, "secret-a")!.publicRaw).not.toEqual(licenseKeys(undefined, "secret-b")!.publicRaw);
    expect(licenseKeys(SEED.toString("base64"), "secret-a")!.publicRaw).toEqual(keys.publicRaw);
    expect(licenseKeys(undefined, undefined)).toBeNull();
  });

  it("the app gets a token for its device with what the plan unlocks", async () => {
    db = await testDb();
    const d = db;
    await migrate(d);
    const outbox: string[] = [];
    const auth = new Auth(d, "license-test-secret-0123456789-0123456789", async (_e, code) => void outbox.push(code));
    const billing = new Billing(d, priceMap(JSON.stringify({ pri_c: "creator" })));
    const keys = keysFromSeed(SEED);
    const licenses = new Licenses(d, keys, new Entitlements(d, billing));
    server = createServer(app({ version: "t", db: d, auth, licenses }));
    await new Promise<void>((done) => server!.listen(0, "127.0.0.1", done));
    const base = `http://127.0.0.1:${(server.address() as AddressInfo).port}`;
    const http = async (method: string, path: string, token?: string, body?: unknown) => {
      const res = await fetch(base + path, { method, headers: { "content-type": "application/json", ...(token ? { authorization: `Bearer ${token}` } : {}) }, body: body === undefined ? undefined : JSON.stringify(body) });
      return { status: res.status, body: (await res.json()) as Record<string, any> };
    };
    expect((await http("GET", "/license/key")).body).toEqual({ algorithm: "ed25519", publicKey: keys.publicRaw.toString("base64") });
    expect((await http("POST", "/license")).status).toBe(401);

    await http("POST", "/auth/start", undefined, { email: "l@devloop.test" });
    const me = (await http("POST", "/auth/verify", undefined, { email: "l@devloop.test", code: outbox.at(-1), deviceName: "PC", acceptTerms: true, machine: "b".repeat(64) })).body;
    const free = (await http("POST", "/license", me.accessToken)).body;
    const payload = verifyLicense(keys, free.token)!;
    expect(payload).toMatchObject({ v: 1, dev: me.deviceId, mach: "b".repeat(64), plan: "free", features: [] });
    expect(payload.exp - payload.iat).toBe(LICENSE_DAYS * 86_400);

    const [account] = await d.query<{ id: string }>("SELECT id FROM accounts WHERE email = 'l@devloop.test'");
    await billing.handle({ event_id: "evt_l", event_type: "subscription.activated", occurred_at: new Date().toISOString(), data: { id: "sub_l", status: "active", custom_data: { accountId: account.id }, items: [{ price: { id: "pri_c" } }] } });
    expect(verifyLicense(keys, (await http("POST", "/license", me.accessToken)).body.token)).toMatchObject({ plan: "creator", features: ["agent", "telemetry"] });

    // Blocked after a chargeback: a reader license.
    await d.query("UPDATE accounts SET billing_blocked_at = now() WHERE id = $1", [account.id]);
    expect(verifyLicense(keys, (await http("POST", "/license", me.accessToken)).body.token)).toMatchObject({ features: [] });
  });
});
