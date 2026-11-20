// Health check body. Keep it free of anything sensitive: it is public.

export type Health = {
  status: "ok" | "degraded";
  service: "pilotblox-server";
  version: string;
  database: "ok" | "down" | "not_configured";
};

export function health(version: string, database: Health["database"] = "not_configured"): Health {
  return { status: database === "down" ? "degraded" : "ok", service: "pilotblox-server", version, database };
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
