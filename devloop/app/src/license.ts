// The app's license (F4.6): checked by the Rust core against the server's
// signed token. Without a plan with the agent the app is a reader: history,
// files and git stay; the agent, dashboards and Roblox actions go.
import { useEffect, useState } from "react";
import { core, type LicenseStatus } from "./core";

const REFRESH_MS = 6 * 60 * 60 * 1000;
let current: LicenseStatus | null = null;
let checkedAt = 0;
let pending: Promise<LicenseStatus> | null = null;
const listeners = new Set<(status: LicenseStatus) => void>();

/** Asks the core again (it renews the token when online). */
export function refreshLicense(): Promise<LicenseStatus> {
  pending ??= core
    .licenseStatus()
    .then((status) => {
      current = status;
      checkedAt = Date.now();
      listeners.forEach((listener) => listener(status));
      return status;
    })
    .finally(() => {
      pending = null;
    });
  return pending;
}

export function useLicense(): LicenseStatus | null {
  const [status, setStatus] = useState(current);
  useEffect(() => {
    listeners.add(setStatus);
    if (!current || Date.now() - checkedAt > REFRESH_MS) void refreshLicense().catch(() => undefined);
    const timer = setInterval(() => void refreshLicense().catch(() => undefined), REFRESH_MS);
    return () => {
      listeners.delete(setStatus);
      clearInterval(timer);
    };
  }, []);
  return status;
}

export const isReader = (status: LicenseStatus | null) => status !== null && status.mode === "reader";
