import { describe, expect, it } from "vitest";
import { CREDITS_PER_USD, formatCredits, toCredits } from "./credits";

describe("credits", () => {
  it("100 credits to the dollar, whole above 10, one decimal below, a trace shown", () => {
    expect(CREDITS_PER_USD).toBe(100);
    expect(toCredits(0.4123)).toBe(41.23);
    expect(formatCredits(18.4, "en")).toBe("1,840");
    expect(formatCredits(18.4, "pt")).toBe("1.840");
    expect(formatCredits(0.4123, "en")).toBe("41");
    expect(formatCredits(0.078, "en")).toBe("7.8");
    expect(formatCredits(-0.29, "en")).toBe("29");
    expect(formatCredits(0.0004, "en")).toBe("< 0.1");
    expect(formatCredits(0, "en")).toBe("0");
  });
});
