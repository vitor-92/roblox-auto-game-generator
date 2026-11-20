// License tokens for the app (F4.6).
//
// The server signs, with Ed25519, what the account's plan unlocks on one
// device; the app checks the signature with the public key built into it and
// keeps working offline for LICENSE_DAYS. Without a plan that includes the
// agent, the app turns into a reader (history and files; no agent, dashboards
// or Roblox actions). Git and files are never locked.
//
// Token: base64url(JSON payload) "." base64url(signature of the first part).
// The signing key comes from DEVLOOP_LICENSE_SEED (32 bytes, base64) or, by
// default, is derived from AUTH_SECRET, so no new secret is needed; changing
// AUTH_SECRET changes the key and needs a new app build.
import { createPrivateKey, createPublicKey, hkdfSync, sign, verify, type KeyObject } from "node:crypto";
import type { Db } from "./db.js";
import type { Entitlements } from "./plans.js";

export const LICENSE_DAYS = 7;
const PKCS8_ED25519 = Buffer.from("302e020100300506032b657004220420", "hex");

export type LicensePayload = {
  v: 1;
  acc: string;
  dev: string;
  /** Hash of the computer's id (F4.3), when the app sent one. */
  mach: string | null;
  plan: string;
  features: string[];
  /** Unix seconds. */
  iat: number;
  exp: number;
};

export type LicenseKeys = { privateKey: KeyObject; publicKey: KeyObject; publicRaw: Buffer };

/** The key pair from a 32-byte seed. */
export function keysFromSeed(seed: Buffer): LicenseKeys {
  if (seed.length !== 32) throw new Error("the license seed must be 32 bytes");
  const privateKey = createPrivateKey({ key: Buffer.concat([PKCS8_ED25519, seed]), format: "der", type: "pkcs8" });
  const publicKey = createPublicKey(privateKey);
  const spki = publicKey.export({ format: "der", type: "spki" });
  return { privateKey, publicKey, publicRaw: spki.subarray(spki.length - 32) };
}

/** DEVLOOP_LICENSE_SEED if set, otherwise derived from the auth secret. */
export function licenseKeys(seedBase64: string | undefined, authSecret: string | undefined): LicenseKeys | null {
  if (seedBase64) return keysFromSeed(Buffer.from(seedBase64, "base64"));
  if (!authSecret) return null;
  return keysFromSeed(Buffer.from(hkdfSync("sha256", authSecret, "devloop-license-v1", "ed25519-seed", 32)));
}

const b64url = (data: Buffer | string) => Buffer.from(data).toString("base64url");

export function signLicense(keys: LicenseKeys, payload: LicensePayload): string {
  const body = b64url(JSON.stringify(payload));
  return `${body}.${b64url(sign(null, Buffer.from(body), keys.privateKey))}`;
}

/** Checks a token (tests; the app has its own check in Rust). */
export function verifyLicense(keys: Pick<LicenseKeys, "publicKey">, token: string): LicensePayload | null {
  const [body, signature, extra] = token.split(".");
  if (!body || !signature || extra !== undefined) return null;
  if (!verify(null, Buffer.from(body), keys.publicKey, Buffer.from(signature, "base64url"))) return null;
  try {
    return JSON.parse(Buffer.from(body, "base64url").toString("utf8")) as LicensePayload;
  } catch {
    return null;
  }
}

export class Licenses {
  constructor(
    private readonly db: Db,
    private readonly keys: LicenseKeys,
    private readonly entitlements: Entitlements | undefined,
    private readonly now: () => Date = () => new Date(),
  ) {}

  get publicKey(): string {
    return this.keys.publicRaw.toString("base64");
  }

  /** A token for this device, with what the account's plan unlocks now. */
  async issue(principal: { accountId: string; deviceId: string }): Promise<{ token: string; expiresAt: string; plan: string; features: string[] }> {
    const [device] = await this.db.query<{ machine_hash: string | null }>("SELECT machine_hash FROM devices WHERE id = $1 AND account_id = $2", [principal.deviceId, principal.accountId]);
    const [account] = await this.db.query<{ billing_blocked_at: Date | null }>("SELECT billing_blocked_at FROM accounts WHERE id = $1", [principal.accountId]);
    const plan = this.entitlements ? await this.entitlements.features(principal.accountId) : { plan: "studio", features: ["agent", "telemetry", "schedules", "autonomy"] };
    // A blocked account (chargeback, F4.5) gets a reader license.
    const features = account?.billing_blocked_at ? [] : [...plan.features];
    const iat = Math.floor(this.now().getTime() / 1000);
    const exp = iat + LICENSE_DAYS * 86_400;
    const token = signLicense(this.keys, { v: 1, acc: principal.accountId, dev: principal.deviceId, mach: device?.machine_hash ?? null, plan: plan.plan, features, iat, exp });
    return { token, expiresAt: new Date(exp * 1000).toISOString(), plan: plan.plan, features };
  }
}
