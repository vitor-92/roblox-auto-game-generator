import { Download, ShieldCheck, Trash2 } from "lucide-react";
import { useState } from "react";
import { core, type AccountStatus } from "../core";
import { useErrorText, useLanguage } from "../language";
import { Button, Card, CardBody, CardHeader } from "../ui";

/** The account's data: export everything PilotBlox keeps, or delete the account. */
export function DataCard({ email, onDeleted }: { email: string; onDeleted: (status: AccountStatus) => void }) {
  const { t } = useLanguage();
  const errorText = useErrorText();
  const [message, setMessage] = useState<{ ok: boolean; text: string } | null>(null);
  const [busy, setBusy] = useState(false);
  const [confirm, setConfirm] = useState("");

  const run = async (action: () => Promise<string | void>) => {
    setBusy(true);
    setMessage(null);
    try {
      const text = await action();
      if (text) setMessage({ ok: true, text });
    } catch (reason) {
      setMessage({ ok: false, text: errorText(reason) });
    } finally {
      setBusy(false);
    }
  };

  return (
    <Card>
      <CardHeader title={t("data.title")} description={t("data.hint")} icon={ShieldCheck} />
      <CardBody className="space-y-5">
        <div className="space-y-2">
          <Button icon={Download} disabled={busy} onClick={() => void run(async () => t("data.exported", { file: await core.exportAccount() }))}>
            {t("data.export")}
          </Button>
        </div>
        <div className="space-y-2 rounded-lg border border-red-200 p-3 dark:border-red-500/30">
          <p className="text-sm font-medium text-red-700 dark:text-red-300">{t("data.delete")}</p>
          <p className="text-sm text-zinc-600 dark:text-zinc-400">{t("data.deleteHint", { email })}</p>
          <div className="flex flex-wrap gap-2">
            <input className="input min-w-0 flex-1" type="email" placeholder={email} value={confirm} onChange={(e) => setConfirm(e.target.value)} />
            <Button
              icon={Trash2}
              disabled={busy || confirm.trim().toLowerCase() !== email.toLowerCase()}
              onClick={() => void run(async () => onDeleted(await core.deleteAccount(confirm)))}
            >
              {t("data.deleteConfirm")}
            </Button>
          </div>
        </div>
        {message && <p className={message.ok ? "break-all text-sm text-emerald-700 dark:text-emerald-300" : "text-sm text-red-600 dark:text-red-400"}>{message.text}</p>}
      </CardBody>
    </Card>
  );
}
