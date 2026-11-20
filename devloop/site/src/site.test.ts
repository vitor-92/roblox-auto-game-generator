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
