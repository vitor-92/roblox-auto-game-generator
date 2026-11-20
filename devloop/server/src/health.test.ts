import { describe, expect, it } from "vitest";
import { health, resolvePort } from "./health.js";

describe("health", () => {
  it("reports ok with the version", () => {
    expect(health("0.1.0")).toEqual({ status: "ok", service: "devloop-server", version: "0.1.0" });
  });

  it("reads PORT and falls back to 4410", () => {
    expect(resolvePort("8080")).toBe(8080);
    expect(resolvePort(undefined)).toBe(4410);
    expect(resolvePort("abc")).toBe(4410);
    expect(resolvePort("70000")).toBe(4410);
  });
});
