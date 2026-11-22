import { describe, expect, it } from "vitest";
import { opensByItself } from "./components/Update";

describe("update dialog", () => {
  const optional = { version: "0.2.0", current: "0.1.0", notes: null, mandatory: false };
  it("an optional update asks once per start; a mandatory one always", () => {
    expect(opensByItself(optional, false)).toBe(true);
    expect(opensByItself(optional, true)).toBe(false);
    expect(opensByItself({ ...optional, mandatory: true }, true)).toBe(true);
  });
});
