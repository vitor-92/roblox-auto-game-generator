import { ExternalLink } from "lucide-react";
import { core } from "../core";
import { useLanguage } from "../language";
import { Button } from "../ui";

/** What the Open Cloud key needs, as the Creator Hub's key page names it. */
export const KEY_PERMISSIONS = [
  { scope: "universe-places", operations: "write", why: "publish" },
  { scope: "developer-product", operations: "read, write", why: "products" },
  { scope: "asset", operations: "read, write", why: "images" },
] as const;

export const CREDENTIALS_URL = "https://create.roblox.com/dashboard/credentials";

/** The steps to create the key on the Creator Hub, with the exact permissions to tick. */
export function KeyGuide() {
  const { t } = useLanguage();
  return (
    <div className="space-y-3 text-sm">
      <ol className="list-decimal space-y-1.5 pl-5 text-zinc-700 dark:text-zinc-300">
        <li>{t("keyGuide.step1")}</li>
        <li>{t("keyGuide.step2")}</li>
        <li>
          {t("keyGuide.step3")}
          <ul className="mt-1.5 space-y-1">
            {KEY_PERMISSIONS.map((p) => (
              <li key={p.scope} className="flex flex-wrap items-baseline gap-x-2">
                <code className="rounded bg-zinc-100 px-1.5 py-0.5 font-mono text-xs text-zinc-800 dark:bg-zinc-800 dark:text-zinc-200">{p.scope}</code>
                <span className="font-mono text-xs text-zinc-500">{p.operations}</span>
                <span className="text-xs text-zinc-500 dark:text-zinc-400">· {t(`keyGuide.why.${p.why}`)}</span>
              </li>
            ))}
          </ul>
        </li>
        <li>{t("keyGuide.step4")}</li>
        <li>{t("keyGuide.step5")}</li>
      </ol>
      <Button size="sm" icon={ExternalLink} onClick={() => void core.openCreatorHub(CREDENTIALS_URL)}>
        {t("keyGuide.open")}
      </Button>
    </div>
  );
}
