import { describe, expect, it } from "vitest";
import { parsePage } from "./App";
import { LANGUAGES, MESSAGES, pickLanguage, translate } from "./i18n";

describe("site", () => {
  it("every language has exactly the English keys, none empty", () => {
    const keys = Object.keys(MESSAGES.en).sort();
    for (const language of LANGUAGES) {
      expect(Object.keys(MESSAGES[language]).sort()).toEqual(keys);
      for (const text of Object.values(MESSAGES[language])) expect(text.trim()).not.toBe("");
    }
  });

  it("fills placeholders and picks the language from the locale", () => {
    expect(translate("pt", "signin.sent", { email: "a@b.c" })).toBe("Enviamos um código de 6 dígitos para a@b.c.");
    expect(pickLanguage("zh-CN")).toBe("zh");
    expect(pickLanguage("fr")).toBe("en");
  });

  it("routes by hash, home otherwise", () => {
    expect(parsePage("#/pricing")).toBe("pricing");
    expect(parsePage("#/account")).toBe("account");
    expect(parsePage("#waitlist")).toBe("home");
    expect(parsePage("")).toBe("home");
    expect(parsePage("#/nope")).toBe("home");
  });

  it("the plans match the price table (DESKTOP.md section 12)", async () => {
    const { PLANS } = await import("./pages/Pricing");
    expect(PLANS.map((p) => [p.id, p.price])).toEqual([["free", 0], ["creator", 29], ["pro", 79], ["studio", 199]]);
    for (const plan of PLANS) for (let i = 1; i <= plan.features; i++) expect(MESSAGES.en).toHaveProperty(`pricing.${plan.id}.${i}`);
  });
});

describe("legal documents", () => {
  it("terms and privacy in English and Portuguese, other languages fall back to English", async () => {
    const { legalDoc, LEGAL_VERSION } = await import("./legal");
    expect(LEGAL_VERSION).toMatch(/^\d{4}-\d{2}-\d{2}$/);
    for (const kind of ["terms", "privacy"] as const) {
      const en = legalDoc(kind, "en");
      const pt = legalDoc(kind, "pt");
      expect(en.fallback).toBe(false);
      expect(pt.fallback).toBe(false);
      expect(pt.doc.sections).toHaveLength(en.doc.sections.length);
      expect(legalDoc(kind, "zh")).toEqual({ doc: en.doc, fallback: true });
      for (const section of [...en.doc.sections, ...pt.doc.sections]) expect(section.body.join("").length).toBeGreaterThan(20);
    }
    // What the product decisions require the terms to say.
    const terms = JSON.stringify(legalDoc("terms", "en").doc);
    for (const must of ["18 years", "not refundable", "12 months", "Paddle", "not affiliated", "our AI provider"]) expect(terms).toContain(must);
  });
});

describe("first-steps guide", () => {
  it("every step has a title and a text in every language", async () => {
    const { GUIDE_STEPS } = await import("./pages/Start");
    for (let n = 1; n <= GUIDE_STEPS; n++) {
      expect(MESSAGES.en).toHaveProperty(`guide.${n}.title`);
      expect(MESSAGES.en).toHaveProperty(`guide.${n}.body`);
    }
    expect(parsePage("#/start")).toBe("start");
  });
});
