// Settings come only from environment variables (Railway sets them on the
// service). Nothing secret has a default.
import { resolvePort } from "./health.js";

export type Config = {
  port: number;
  production: boolean;
  databaseUrl: string | null;
  /** Signs access tokens; at least 32 characters. */
  authSecret: string | null;
  /** No e-mail provider yet: login codes go to the server log (operators only). */
  logLoginCodes: boolean;
  /** The unauthenticated tool bridge of the F0.3 prototype: local only. */
  devBridge: boolean;
};

export function readConfig(env: Record<string, string | undefined>): Config {
  const production = env.NODE_ENV === "production";
  const databaseUrl = env.DATABASE_URL?.trim() || null;
  if (production && !databaseUrl) throw new Error("DATABASE_URL is required in production");
  const authSecret = env.AUTH_SECRET?.trim() || null;
  if (production && !authSecret) throw new Error("AUTH_SECRET is required in production");
  if (authSecret && authSecret.length < 32) throw new Error("AUTH_SECRET must have at least 32 characters");
  const devBridge = env.DEVLOOP_DEV_BRIDGE === "1";
  if (production && devBridge) throw new Error("DEVLOOP_DEV_BRIDGE must not be set in production: the bridge has no authentication yet");
  return {
    port: resolvePort(env.PORT),
    production,
    databaseUrl,
    authSecret,
    logLoginCodes: env.DEVLOOP_LOG_LOGIN_CODES === "1" || !production,
    devBridge,
  };
}
