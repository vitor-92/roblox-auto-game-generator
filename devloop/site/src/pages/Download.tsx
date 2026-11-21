import { ArrowRight, Monitor, Terminal } from "lucide-react";
import { useLanguage } from "../language";
import { Badge, Card, Page, PageHeader } from "../ui";

/** Installers come with F5 (signed Windows installer, AppImage and .deb); until then, the waiting list. */
export function Download() {
  const { t } = useLanguage();
  return (
    <Page width="medium">
      <PageHeader eyebrow={t("download.eyebrow")} title={t("download.title")} description={t("download.body")} />
      <div className="grid gap-4 sm:grid-cols-2">
        {[
          { icon: Monitor, label: t("download.windows") },
          { icon: Terminal, label: t("download.linux") },
        ].map(({ icon: Icon, label }) => (
          <Card key={label} className="flex items-center gap-4 p-5">
            <div className="rounded-lg bg-indigo-50 p-2.5 text-indigo-700 dark:bg-indigo-500/10 dark:text-indigo-200">
              <Icon className="h-6 w-6" />
            </div>
            <div className="mr-auto">
              <p className="font-semibold text-zinc-900 dark:text-zinc-50">{label}</p>
            </div>
            <Badge tone="amber">{t("download.soon")}</Badge>
          </Card>
        ))}
      </div>
      <a href="#/" onClick={() => setTimeout(() => document.getElementById("waitlist")?.scrollIntoView(), 50)} className="btn-yellow">
        {t("hero.cta")}
        <ArrowRight className="h-4 w-4" />
      </a>
    </Page>
  );
}
