// Health check body. Keep it free of anything sensitive: it is public.

export type Health = {
  status: "ok" | "degraded";
  service: "pilotblox-server";
  version: string;
  /** The deployed commit, short (Railway sets RAILWAY_GIT_COMMIT_SHA); absent locally. */
  commit?: string;
  database: "ok" | "down" | "not_configured";
};

/** The first 7 characters of a commit hash, or nothing when it is not one. */
export function shortCommit(raw: string | undefined): string | undefined {
  return raw && /^[0-9a-f]{7,40}$/i.test(raw) ? raw.slice(0, 7).toLowerCase() : undefined;
}

export function health(version: string, database: Health["database"] = "not_configured", commit = shortCommit(process.env.RAILWAY_GIT_COMMIT_SHA)): Health {
  return { status: database === "down" ? "degraded" : "ok", service: "pilotblox-server", version, ...(commit ? { commit } : {}), database };
}

/** HTTP status for a health body: 503 tells Railway the instance is not ready. */
export function healthStatus(body: Health): number {
  return body.status === "ok" ? 200 : 503;
}

/** Port from the PORT variable (Railway sets it), 4410 locally. */
export function resolvePort(raw: string | undefined): number {
  const port = Number(raw);
  return Number.isInteger(port) && port > 0 && port < 65536 ? port : 4410;
}
