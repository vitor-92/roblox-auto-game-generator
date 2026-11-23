import { Loader2, LogIn, LogOut, ShieldAlert, UserRound } from "lucide-react";
import { useCallback, useEffect, useState } from "react";
import { core, type RobloxStatus } from "../core";
import { useErrorText, useLanguage } from "../language";
import { Button, Card, CardBody, CardHeader } from "../ui";

/** The creator's Roblox sign-in, read once per screen that needs it. */
export function useRobloxStatus(): { status: RobloxStatus | null; reload: () => void } {
  const [status, setStatus] = useState<RobloxStatus | null>(null);
  const reload = useCallback(() => {
    core.robloxStatus().then(setStatus, () => setStatus({ signedIn: false, account: null, ended: false }));
  }, []);
  useEffect(reload, [reload]);
  return { status, reload };
}

/**
 * Signing in to Roblox (decision 14): Roblox's own login page opens in an app
 * window; the session goes to the system vault and never leaves this computer.
 */
export function RobloxSignIn() {
  const { t } = useLanguage();
  const errorText = useErrorText();
  const { status, reload } = useRobloxStatus();
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);

  const signIn = async () => {
    setBusy(true);
    setError(null);
    try {
      await core.robloxSignIn();
      reload();
    } catch (reason) {
      setError(errorText(reason));
    } finally {
      setBusy(false);
    }
  };

  const signOut = async () => {
    setError(null);
    try {
      await core.robloxSignOut();
      reload();
    } catch (reason) {
      setError(errorText(reason));
    }
  };

  const account = status?.signedIn ? status.account : null;
  return (
    <Card>
      <CardHeader
        title={t("robloxAccount.title")}
        description={t("robloxAccount.hint")}
        icon={UserRound}
        action={
          account && (
            <Button size="sm" variant="ghost" icon={LogOut} onClick={() => void signOut()}>
              {t("robloxAccount.signOut")}
            </Button>
          )
        }
      />
      <CardBody className="space-y-4 text-sm">
        {account ? (
          <div className="space-y-1">
            <p className="font-medium text-emerald-700 dark:text-emerald-400">{t("robloxAccount.signedIn", { name: account.displayName, user: account.name })}</p>
            <p className="text-zinc-500 dark:text-zinc-400">{t("robloxAccount.signOutHint")}</p>
          </div>
        ) : (
          <div className="flex flex-wrap items-center gap-3">
            <Button variant="primary" icon={busy ? Loader2 : LogIn} disabled={busy || !status} onClick={() => void signIn()}>
              {t("robloxAccount.signIn")}
            </Button>
            <span className="text-zinc-500 dark:text-zinc-400">{busy ? t("robloxAccount.signingIn") : t("robloxAccount.none")}</span>
          </div>
        )}
        {status?.ended && !account && <p className="text-amber-700 dark:text-amber-300">{t("robloxAccount.ended")}</p>}
        <p className="text-zinc-600 dark:text-zinc-400">{t("robloxAccount.where")}</p>
        <p className="flex items-start gap-2 rounded-lg bg-amber-50 px-3 py-2 text-amber-900 dark:bg-amber-500/10 dark:text-amber-100">
          <ShieldAlert className="mt-0.5 h-4 w-4 shrink-0" />
          {t("robloxAccount.warning")}
        </p>
        {error && <p className="text-red-600 dark:text-red-400">{error}</p>}
      </CardBody>
    </Card>
  );
}
