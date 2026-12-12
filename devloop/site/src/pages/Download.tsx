import { Download as DownloadIcon, Monitor, Terminal } from "lucide-react";
import { API } from "../api";
import { useLanguage } from "../language";
import { Badge, Card, Page, PageHeader } from "../ui";

/** Windows installer from the server (the newest release on the update feed); Linux comes later. */
export function Download() {
  const { t } = useLanguage();
  return (
    <Page width="medium">
      <PageHeader eyebrow={t("download.eyebrow")} title={t("download.title")} description={t("download.body")} />
      <div className="grid gap-4 sm:grid-cols-2">
        <Card className="flex items-center gap-4 p-5">
          <div className="rounded-lg bg-indigo-50 p-2.5 text-indigo-700 dark:bg-indigo-500/10 dark:text-indigo-200">
            <Monitor className="h-6 w-6" />
          </div>
          <div className="mr-auto">
            <p className="font-semibold text-zinc-900 dark:text-zinc-50">{t("download.windows")}</p>
          </div>
          <a href={`${API}/downloads/latest/windows`} className="btn-yellow">
            <DownloadIcon className="h-4 w-4" />
            {t("download.get")}
          </a>
        </Card>
        <Card className="flex items-center gap-4 p-5">
          <div className="rounded-lg bg-indigo-50 p-2.5 text-indigo-700 dark:bg-indigo-500/10 dark:text-indigo-200">
            <Terminal className="h-6 w-6" />
          </div>
          <div className="mr-auto">
            <p className="font-semibold text-zinc-900 dark:text-zinc-50">{t("download.linux")}</p>
          </div>
          <Badge tone="amber">{t("download.soon")}</Badge>
        </Card>
      </div>
    </Page>
  );
}
