import { describe, expect, it } from "vitest";
import { LANGUAGES, MESSAGES, pickLanguage, translate } from "./i18n";

describe("i18n", () => {
  it("every language has exactly the English keys, none empty", () => {
    const keys = Object.keys(MESSAGES.en).sort();
    for (const language of LANGUAGES) {
      expect(Object.keys(MESSAGES[language]).sort()).toEqual(keys);
      for (const text of Object.values(MESSAGES[language])) {
        expect(text.trim()).not.toBe("");
      }
    }
  });

  it("fills placeholders and leaves unknown ones visible", () => {
    expect(translate("en", "app.coreVersion", { version: "0.1.0" })).toBe("PilotBlox 0.1.0");
    expect(translate("en", "app.coreVersion")).toBe("PilotBlox {version}");
    // A status this app has no text for shows as it came.
    expect(translate("pt", "ads.delivery.BRAND_NEW" as never)).toBe("BRAND_NEW");
  });

  it("picks the language from the locale, English otherwise", () => {
    expect(pickLanguage("pt-BR")).toBe("pt");
    expect(pickLanguage("zh-Hans-CN")).toBe("zh");
    expect(pickLanguage("es")).toBe("es");
    expect(pickLanguage("fr-FR")).toBe("en");
    expect(pickLanguage(undefined)).toBe("en");
  });
});
