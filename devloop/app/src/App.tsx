import { useEffect, useState } from "react";
import { invoke } from "@tauri-apps/api/core";
import { LANGUAGES, type Language, pickLanguage, translate } from "./i18n";
import "./App.css";

type CoreInfo = { name: string; version: string };

function App() {
  const [language, setLanguage] = useState<Language>(() => pickLanguage(navigator.language));
  const [core, setCore] = useState<CoreInfo | null>(null);
  const [coreFailed, setCoreFailed] = useState(false);

  useEffect(() => {
    invoke<CoreInfo>("core_info")
      .then(setCore)
      .catch(() => setCoreFailed(true));
  }, []);

  const t = (key: Parameters<typeof translate>[1], vars?: Record<string, string>) =>
    translate(language, key, vars);

  return (
    <main className="shell">
      <h1>DevLoop</h1>
      <p>{t("app.tagline")}</p>
      <p className="muted">
        {core ? t("app.coreVersion", { version: core.version }) : coreFailed ? t("app.coreUnavailable") : "…"}
      </p>
      <label className="muted">
        {t("app.language")}{" "}
        <select value={language} onChange={(e) => setLanguage(e.currentTarget.value as Language)}>
          {LANGUAGES.map((code) => (
            <option key={code} value={code}>
              {code}
            </option>
          ))}
        </select>
      </label>
    </main>
  );
}

export default App;
