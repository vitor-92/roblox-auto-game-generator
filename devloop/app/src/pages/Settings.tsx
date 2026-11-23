import { Languages, Moon, Sun } from "lucide-react";
import { LANGUAGE_NAMES, LANGUAGES, type Language } from "../i18n";
import { useLanguage } from "../language";
import { SETTINGS_TABS, settingsHref, type SettingsTab } from "../routes";
import { useTheme } from "../theme";
import { Button, Card, CardBody, CardHeader, PageHeader, Tabs } from "../ui";
import { Account } from "./Account";
import { ClaudeAccount } from "./ClaudeAccount";
import { KeySettings } from "./KeySettings";
import { RobloxSignIn } from "../components/RobloxSignIn";

function Appearance() {
  const { t, language, setLanguage } = useLanguage();
  const [theme, setTheme] = useTheme();
  return (
    <Card>
      <CardHeader title={t("settings.appearance")} description={t("settings.appearanceHint")} icon={Languages} />
      <CardBody className="space-y-4">
        <label className="flex items-center justify-between gap-4 text-sm text-zinc-700 dark:text-zinc-300">
          {t("app.language")}
          <select className="input w-44" value={language} onChange={(e) => setLanguage(e.target.value as Language)}>
            {LANGUAGES.map((code) => (
              <option key={code} value={code}>
                {LANGUAGE_NAMES[code]}
              </option>
            ))}
          </select>
        </label>
        <div className="flex items-center justify-between gap-4 text-sm text-zinc-700 dark:text-zinc-300">
          {t("settings.theme")}
          <div className="flex gap-2">
            <Button variant={theme === "light" ? "primary" : "secondary"} icon={Sun} onClick={() => setTheme("light")}>
              {t("theme.light")}
            </Button>
            <Button variant={theme === "dark" ? "primary" : "secondary"} icon={Moon} onClick={() => setTheme("dark")}>
              {t("theme.dark")}
            </Button>
          </div>
        </div>
      </CardBody>
    </Card>
  );
}

/** Everything that is about the creator, not about one game: account and credits, the Roblox key and sign-in, language and theme. */
export function Settings({ tab }: { tab: SettingsTab }) {
  const { t } = useLanguage();
  return (
    <div className="max-w-3xl space-y-6">
      <PageHeader title={t("nav.settings")} description={t("settings.subtitle")} />
      <Tabs value={tab} onChange={(next) => (window.location.hash = settingsHref(next))} items={SETTINGS_TABS.map((value) => ({ value, label: t(`settings.tab.${value}`) }))} />
      {tab === "account" && <Account />}
      {tab === "claude" && <ClaudeAccount />}
      {tab === "key" && (
        <>
          <KeySettings />
          <RobloxSignIn />
        </>
      )}
      {tab === "appearance" && <Appearance />}
    </div>
  );
}
