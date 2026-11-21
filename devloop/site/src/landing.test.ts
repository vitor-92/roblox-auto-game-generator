import { describe, expect, it } from "vitest";
import { LANGUAGES, MESSAGES } from "./i18n";
import { KEEP_DAYS, pickSource, readSource } from "./source";

describe("where visitors come from (U4)", () => {
  it("reads the link's tags, else the site that linked here (not our own)", () => {
    expect(readSource("?ref=ana&utm_source=yt&utm_campaign=beta&x=1", "https://google.com/", "pilotblox.com")).toEqual({ ref: "ana", utm_source: "yt", utm_campaign: "beta" });
    expect(readSource("", "https://www.reddit.com/r/roblox", "pilotblox.com")).toEqual({ referrer: "www.reddit.com" });
    expect(readSource("", "https://pilotblox.com/#/pricing", "pilotblox.com")).toBeNull();
    expect(readSource("?ref=", "not a url", "pilotblox.com")).toBeNull();
    expect(readSource(`?ref=${"a".repeat(100)}`, "", "x")?.ref).toHaveLength(64);
  });

  it("keeps the first origin for 30 days, then the next one with tags", () => {
    const day = 86_400_000;
    const first = { source: { ref: "ana" }, at: 0 };
    expect(pickSource(null, { ref: "ana" }, 0)).toEqual(first);
    expect(pickSource(first, { utm_source: "tiktok" }, 5 * day)).toEqual(first);
    expect(pickSource(first, null, 5 * day)).toEqual(first);
    expect(pickSource(first, { utm_source: "tiktok" }, KEEP_DAYS * day)).toEqual({ source: { utm_source: "tiktok" }, at: KEEP_DAYS * day });
    expect(pickSource(first, null, KEEP_DAYS * day)).toBeNull();
  });
});

describe("landing page (U4)", () => {
  it("every step, feature, trust card and question has its texts", async () => {
    const { STEPS, FEATURES, FAQ, shotUrl } = await import("./pages/Home");
    const en = MESSAGES.en as Record<string, string>;
    for (const { key } of STEPS) for (const part of ["title", "body"]) expect(en).toHaveProperty(`land.step.${key}.${part}`);
    for (const { key, step } of FEATURES) {
      for (const part of ["title", "body", "1", "2", "3"]) expect(en).toHaveProperty(`land.f.${key}.${part}`);
      expect(STEPS[step - 1]).toBeDefined();
    }
    for (let n = 1; n <= FAQ; n++) for (const part of ["q", "a"]) expect(en).toHaveProperty(`land.faq.${n}.${part}`);
    // The screens exist in every language.
    for (const language of LANGUAGES) for (const { shot } of FEATURES) expect(shotUrl(shot, language)).toMatch(new RegExp(`${shot}-${language}`));
  });
});

describe("checkout page (F4.5b)", () => {
  it("opens only for a Paddle transaction id in the address", async () => {
    const { transactionFrom, isSandbox, PADDLE_CLIENT_TOKEN } = await import("./paddle");
    expect(transactionFrom("?_ptxn=txn_01m800p8q3w5fvksj2rr8dth1h")).toBe("txn_01m800p8q3w5fvksj2rr8dth1h");
    expect(transactionFrom("?ref=x")).toBeNull();
    expect(transactionFrom("?_ptxn=<script>")).toBeNull();
    // Sandbox until the live account is approved.
    expect(isSandbox(PADDLE_CLIENT_TOKEN)).toBe(true);
  });
});
