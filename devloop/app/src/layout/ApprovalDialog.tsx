import { ShieldAlert } from "lucide-react";
import { useEffect, useState } from "react";
import { core, type ApprovalRequest } from "../core";
import { useLanguage } from "../language";
import { Button } from "../ui";

/** Shows the agent's pending external action (publish, products) and sends
 * the creator's answer. Nothing outside the computer happens without it. */
export function ApprovalDialog() {
  const { t } = useLanguage();
  const [request, setRequest] = useState<ApprovalRequest | null>(null);
  const [busy, setBusy] = useState(false);

  useEffect(() => {
    let alive = true;
    const poll = () => core.pendingApproval().then((r) => alive && setRequest(r), () => undefined);
    void poll();
    const timer = setInterval(poll, 1000);
    return () => {
      alive = false;
      clearInterval(timer);
    };
  }, []);

  if (!request) return null;

  const answer = async (approve: boolean) => {
    setBusy(true);
    try {
      await core.decideApproval(request.id, approve);
      setRequest(null);
    } finally {
      setBusy(false);
    }
  };

  const live = request.kind === "publish_live";
  return (
    <div className="fixed inset-0 z-50 flex items-center justify-center bg-zinc-950/50 p-4 backdrop-blur-sm" role="dialog" aria-modal="true">
      <div className="w-full max-w-lg rounded-xl border border-zinc-200 bg-white shadow-2xl dark:border-zinc-800 dark:bg-zinc-900">
        <div className="flex items-start gap-3 border-b border-zinc-100 px-5 py-4 dark:border-zinc-800">
          <div className={live ? "rounded-lg bg-red-100 p-2 text-red-600 dark:bg-red-950 dark:text-red-400" : "rounded-lg bg-amber-100 p-2 text-amber-600 dark:bg-amber-950 dark:text-amber-400"}>
            <ShieldAlert className="h-5 w-5" />
          </div>
          <div>
            <h2 className="font-semibold text-zinc-900 dark:text-zinc-50">{t(`approval.${request.kind}`)}</h2>
            <p className="text-sm text-zinc-500 dark:text-zinc-400">{t("approval.project", { project: request.project })}</p>
          </div>
        </div>
        <div className="space-y-4 px-5 py-4">
          <ul className="list-disc space-y-1 pl-5 text-sm text-zinc-800 dark:text-zinc-200">
            {request.details.map((line, i) => (
              <li key={i}>{line}</li>
            ))}
          </ul>
          {request.reason && (
            <div>
              <p className="text-xs font-medium uppercase tracking-wide text-zinc-500">{t("approval.reason")}</p>
              <p className="mt-1 whitespace-pre-wrap text-sm text-zinc-700 dark:text-zinc-300">{request.reason}</p>
            </div>
          )}
        </div>
        <div className="flex justify-end gap-2 border-t border-zinc-100 px-5 py-3 dark:border-zinc-800">
          <Button variant="ghost" disabled={busy} onClick={() => void answer(false)}>
            {t("approval.decline")}
          </Button>
          <Button variant="primary" disabled={busy} onClick={() => void answer(true)}>
            {t("approval.approve")}
          </Button>
        </div>
      </div>
    </div>
  );
}
