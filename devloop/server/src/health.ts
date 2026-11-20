// Health check body. Keep it free of anything sensitive: it is public.

export type Health = { status: "ok"; service: "devloop-server"; version: string };

export function health(version: string): Health {
  return { status: "ok", service: "devloop-server", version };
}

/** Port from the PORT variable (Railway sets it), 4410 locally. */
export function resolvePort(raw: string | undefined): number {
  const port = Number(raw);
  return Number.isInteger(port) && port > 0 && port < 65536 ? port : 4410;
}
