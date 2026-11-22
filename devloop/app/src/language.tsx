// The interface language as React context: `useT()` returns `t(key, vars)`.
import { createContext, useCallback, useContext, useEffect, useMemo, useState, type ReactNode } from "react";
import { LANGUAGES, pickLanguage, translate, type Language, type MessageKey } from "./i18n";
import { asCoreError, errorKey } from "./core";

type Context = {
  language: Language;
  setLanguage: (language: Language) => void;
  t: (key: MessageKey, vars?: Record<string, string | number>) => string;
};

const LanguageContext = createContext<Context | null>(null);

function initialLanguage(): Language {
  try {
    const saved = localStorage.getItem("pilotblox.language");
    if (saved && (LANGUAGES as readonly string[]).includes(saved)) return saved as Language;
  } catch {
    // storage unavailable
  }
  return pickLanguage(navigator.language);
}

export function LanguageProvider({ children }: { children: ReactNode }) {
  const [language, setLanguage] = useState<Language>(initialLanguage);
  useEffect(() => {
    document.documentElement.lang = language;
    try {
      localStorage.setItem("pilotblox.language", language);
    } catch {
      // storage unavailable
    }
  }, [language]);
  const value = useMemo<Context>(
    () => ({ language, setLanguage, t: (key, vars) => translate(language, key, vars) }),
    [language],
  );
  return <LanguageContext.Provider value={value}>{children}</LanguageContext.Provider>;
}

export function useLanguage(): Context {
  const context = useContext(LanguageContext);
  if (!context) throw new Error("useLanguage outside LanguageProvider");
  return context;
}

/** Translated text for an error thrown by a core call. The same function until the language changes, so it is safe in effect dependencies. */
export function useErrorText(): (reason: unknown) => string {
  const { t } = useLanguage();
  return useCallback(
    (reason: unknown) => {
      const error = asCoreError(reason);
      return t(errorKey(error), { message: error.message });
    },
    [t],
  );
}
