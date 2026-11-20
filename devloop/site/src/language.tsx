import { createContext, useContext, useEffect, useMemo, useState, type ReactNode } from "react";
import { pickLanguage, translate, type Language, type MessageKey } from "./i18n";
import { ApiError } from "./api";

type LanguageValue = {
  language: Language;
  setLanguage: (language: Language) => void;
  t: (key: MessageKey, vars?: Record<string, string | number>) => string;
};

const LanguageContext = createContext<LanguageValue | null>(null);
const KEY = "pilotblox.language";

function initial(): Language {
  try {
    const saved = localStorage.getItem(KEY);
    if (saved) return pickLanguage(saved);
  } catch {
    // storage blocked
  }
  return pickLanguage(navigator.language);
}

export function LanguageProvider({ children }: { children: ReactNode }) {
  const [language, setLanguage] = useState<Language>(initial);
  useEffect(() => {
    document.documentElement.lang = language === "zh" ? "zh-CN" : language;
    try {
      localStorage.setItem(KEY, language);
    } catch {
      // storage blocked
    }
  }, [language]);
  const value = useMemo<LanguageValue>(() => ({ language, setLanguage, t: (key, vars) => translate(language, key, vars) }), [language]);
  return <LanguageContext.Provider value={value}>{children}</LanguageContext.Provider>;
}

export function useLanguage(): LanguageValue {
  const value = useContext(LanguageContext);
  if (!value) throw new Error("useLanguage outside LanguageProvider");
  return value;
}

const KNOWN = new Set(["terms_required", "invalid_email", "invalid_code", "too_many_codes", "rate_limited", "not_configured", "offline"]);

/** An API error in the visitor's language. */
export function useErrorText(): (reason: unknown) => string {
  const { t } = useLanguage();
  return (reason) => {
    if (reason instanceof ApiError && KNOWN.has(reason.code)) return t(`error.${reason.code}` as MessageKey);
    return t("error.unknown", { message: reason instanceof Error ? reason.message : String(reason) });
  };
}
