import { useState, type FormEvent } from "react";
import { api } from "../api";
import { useErrorText, useLanguage } from "../language";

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
    <section className="mx-auto max-w-md space-y-6 px-4 py-16 sm:px-6">
      <div className="space-y-2">
        <h1 className="text-3xl font-bold text-zinc-900 dark:text-zinc-50">{t("signin.title")}</h1>
        <p className="text-zinc-600 dark:text-zinc-400">{t("signin.body")}</p>
      </div>
      <div className="card space-y-4 p-6">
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
            <button type="submit" className="btn-primary" disabled={busy}>
              {t("signin.send")}
            </button>
          </form>
        ) : (
          <form
            className="space-y-3"
            onSubmit={run(async () => {
              await api.verify(sentTo, code, accept);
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
              <input type="checkbox" className="mt-0.5" checked={accept} onChange={(e) => setAccept(e.target.checked)} />
              <span>
                {t("legal.accept.before")}{" "}
                <a href="#/terms" target="_blank" className="text-indigo-600 underline dark:text-indigo-300">
                  {t("legal.terms")}
                </a>{" "}
                {t("legal.accept.and")}{" "}
                <a href="#/privacy" target="_blank" className="text-indigo-600 underline dark:text-indigo-300">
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
      </div>
    </section>
  );
}
