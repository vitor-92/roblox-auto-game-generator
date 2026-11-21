import { useState, type FormEvent } from "react";
import { api } from "../api";
import { useErrorText, useLanguage } from "../language";
import { currentSource } from "../source";
import { Card, CardBody, Page, PageHeader } from "../ui";

export function SignIn() {
  const { t } = useLanguage();
  const errorText = useErrorText();
  const [email, setEmail] = useState("");
  const [sentTo, setSentTo] = useState<string | null>(null);
  const [code, setCode] = useState("");
  const [accept, setAccept] = useState(false);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);

  const run = (action: () => Promise<void>) => async (event: FormEvent) => {
    event.preventDefault();
    setBusy(true);
    setError(null);
    try {
      await action();
    } catch (reason) {
      setError(errorText(reason));
    } finally {
      setBusy(false);
    }
  };

  return (
    <Page width="narrow">
      <PageHeader title={t("signin.title")} description={t("signin.body")} />
      <Card>
        <CardBody className="space-y-4 p-6">
        {!sentTo ? (
          <form
            className="space-y-3"
            onSubmit={run(async () => {
              await api.startSignIn(email);
              setSentTo(email.trim());
            })}
          >
            <label className="block space-y-1">
              <span className="text-sm font-medium text-zinc-700 dark:text-zinc-300">{t("signin.email")}</span>
              <input className="input w-full" type="email" required autoComplete="email" value={email} onChange={(e) => setEmail(e.target.value)} />
            </label>
            <button type="submit" className="btn-primary w-full" disabled={busy}>
              {t("signin.send")}
            </button>
          </form>
        ) : (
          <form
            className="space-y-3"
            onSubmit={run(async () => {
              await api.verify(sentTo, code, accept, currentSource());
              window.location.hash = "#/account";
            })}
          >
            <p className="text-sm text-zinc-600 dark:text-zinc-400">{t("signin.sent", { email: sentTo })}</p>
            <label className="block space-y-1">
              <span className="text-sm font-medium text-zinc-700 dark:text-zinc-300">{t("signin.code")}</span>
              <input
                className="input w-40 font-mono tracking-widest"
                inputMode="numeric"
                autoComplete="one-time-code"
                maxLength={6}
                required
                value={code}
                onChange={(e) => setCode(e.target.value.replace(/\D/g, ""))}
              />
            </label>
            <label className="flex items-start gap-2 text-sm text-zinc-700 dark:text-zinc-300">
              <input type="checkbox" className="mt-0.5 h-4 w-4 rounded border-zinc-300 text-indigo-600 focus:ring-indigo-500" checked={accept} onChange={(e) => setAccept(e.target.checked)} />
              <span>
                {t("legal.accept.before")}{" "}
                <a href="#/terms" target="_blank" className="link">
                  {t("legal.terms")}
                </a>{" "}
                {t("legal.accept.and")}{" "}
                <a href="#/privacy" target="_blank" className="link">
                  {t("legal.privacy")}
                </a>
                {t("legal.accept.after")}
              </span>
            </label>
            <div className="flex gap-3">
              <button type="submit" className="btn-primary" disabled={busy || code.length !== 6}>
                {t("signin.enter")}
              </button>
              <button type="button" className="btn-secondary" onClick={() => setSentTo(null)}>
                {t("signin.other")}
              </button>
            </div>
          </form>
        )}
        {error && <p className="text-sm text-red-600 dark:text-red-400">{error}</p>}
        </CardBody>
      </Card>
    </Page>
  );
}
