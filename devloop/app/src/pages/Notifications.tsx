import clsx from "clsx";
import { AlertTriangle, Bell, CheckCheck, Rocket, RotateCcw, ShieldQuestion } from "lucide-react";
import { useEffect, useState } from "react";
import { core, type Notice, type Notices } from "../core";
import { isMessageKey, type MessageKey } from "../i18n";
import { useErrorText, useLanguage } from "../language";
import { Card, EmptyState, PageHeader, Skeleton } from "../ui";

const ICONS: Record<string, typeof Bell> = {
  approval: ShieldQuestion,
  published: Rocket,
  errors_rising: AlertTriangle,
  retention_falling: AlertTriangle,
  no_data: AlertTriangle,
  version_worse: AlertTriangle,
  rolled_back: RotateCcw,
};

/** The translation key of a notice: its kind, plus the variant some kinds have. */
export function noticeKey(notice: Pick<Notice, "kind" | "params">): string {
  if (notice.kind === "approval") return `notice.approval_${notice.params.action === "products" ? "products" : "publish"}`;
  if (notice.kind === "published") return `notice.published_${notice.params.live === true ? "live" : "saved"}`;
  return `notice.${notice.kind}`;
}

/** Title and text in the creator's language; the server's English text when the kind is new to this app. */
function useNoticeText() {
  const { t } = useLanguage();
  return (notice: Notice) => {
    const key = noticeKey(notice);
    const vars = Object.fromEntries(Object.entries(notice.params).map(([k, v]) => [k, typeof v === "boolean" ? String(v) : v]));
    const title = `${key}.title`;
    const body = `${key}.body`;
    if (!isMessageKey(title) || !isMessageKey(body)) return { title: notice.title, body: notice.body };
    return { title: t(title as MessageKey, vars), body: t(body as MessageKey, vars) };
  };
}

/** Notices from PilotBlox: approvals waiting, versions published, alerts about a game's numbers. */
export function Notifications() {
  const { t, language } = useLanguage();
  const errorText = useErrorText();
  const text = useNoticeText();
  const [notices, setNotices] = useState<Notices | null>(null);
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    // Opening the page reads them: the unread ones keep their mark this time.
    core.notifications().then(
      (list) => {
        setNotices(list);
        if (list.unread > 0) void core.notificationsRead().catch(() => undefined);
      },
      (reason) => setError(errorText(reason)),
    );
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);

  return (
    <div className="max-w-3xl space-y-6">
      <PageHeader title={t("notifications.title")} description={t("notifications.subtitle")} />
      {error && <p className="text-sm text-red-600 dark:text-red-400">{error}</p>}
      {!notices && !error && <Skeleton className="h-40" />}
      {notices && notices.notifications.length === 0 && (
        <Card>
          <EmptyState icon={CheckCheck} title={t("notifications.none")}>
            {t("notifications.noneHint")}
          </EmptyState>
        </Card>
      )}
      {notices && notices.notifications.length > 0 && (
        <Card>
          <ul className="divide-y divide-zinc-100 dark:divide-zinc-800">
            {notices.notifications.map((notice) => {
              const Icon = ICONS[notice.kind] ?? Bell;
              const alert = ["errors_rising", "retention_falling", "no_data", "version_worse", "rolled_back"].includes(notice.kind);
              const { title, body } = text(notice);
              return (
                <li key={notice.id} className={clsx("flex gap-3 px-5 py-4", !notice.read && "bg-amber-50/60 dark:bg-amber-500/5")}>
                  <Icon className={clsx("mt-0.5 h-5 w-5 shrink-0", alert ? "text-amber-500" : "text-indigo-500")} />
                  <div className="min-w-0 flex-1">
                    <div className="flex flex-wrap items-baseline justify-between gap-2">
                      <p className="text-sm font-medium text-zinc-900 dark:text-zinc-100">{title}</p>
                      <span className="text-xs text-zinc-500">{new Date(notice.createdAt).toLocaleString(language, { dateStyle: "short", timeStyle: "short" })}</span>
                    </div>
                    <p className="mt-1 text-sm text-zinc-600 dark:text-zinc-400">{body}</p>
                  </div>
                </li>
              );
            })}
          </ul>
        </Card>
      )}
    </div>
  );
}
