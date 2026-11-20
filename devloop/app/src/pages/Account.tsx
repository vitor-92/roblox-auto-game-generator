import { LogOut, Mail, MonitorSmartphone, Trash2, UserRound } from "lucide-react";
import { useEffect, useState, type FormEvent } from "react";
import { core, type AccountStatus } from "../core";
import { useErrorText, useLanguage } from "../language";
import { Badge, Button, Card, CardBody, CardHeader, PageHeader, Skeleton } from "../ui";
import { LimitsCard } from "../components/LimitsCard";
import { DataCard } from "../components/DataCard";
import { WalletCard } from "../components/WalletCard";
import { refreshLicense } from "../license";

function defaultDeviceName(): string {
  const platform = navigator.userAgent.includes("Windows") ? "Windows" : navigator.userAgent.includes("Linux") ? "Linux" : "PC";
  return `${platform} PC`;
}

export function Account() {
  const { t } = useLanguage();
  const errorText = useErrorText();
  const [status, setStatus] = useState<AccountStatus | null>(null);
  const [email, setEmail] = useState("");
  const [sentTo, setSentTo] = useState<string | null>(null);
  const [code, setCode] = useState("");
  const [deviceName, setDeviceName] = useState(defaultDeviceName);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [accept, setAccept] = useState(false);

  // Signing in or out changes the license (reader mode without a plan).
  useEffect(() => {
    if (status) void refreshLicense().catch(() => undefined);
  }, [status?.signedIn]);

  const run = async (action: () => Promise<void>) => {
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

  useEffect(() => {
    void run(async () => setStatus(await core.accountStatus()));
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);

  const send = (event: FormEvent) => {
    event.preventDefault();
    void run(async () => {
      await core.signInStart(email);
      setSentTo(email.trim());
      setCode("");
    });
  };

  const verify = (event: FormEvent) => {
    event.preventDefault();
    void run(async () => {
      setStatus(await core.signInVerify(sentTo ?? email, code, deviceName, accept));
      setSentTo(null);
    });
  };

  return (
    <div className="max-w-2xl space-y-6">
      <PageHeader title={t("account.title")} description={t("account.subtitle")} />
      {!status && !error && <Skeleton className="h-40" />}
      {error && <p className="rounded-lg bg-red-50 px-4 py-3 text-sm text-red-700 dark:bg-red-950/40 dark:text-red-300">{error}</p>}

      {status && !status.signedIn && (
        <Card>
          <CardHeader title={t("account.title")} icon={Mail} />
          <CardBody>
            {sentTo === null ? (
              <form className="space-y-3" onSubmit={send}>
                <label className="block">
                  <span className="text-sm font-medium text-zinc-700 dark:text-zinc-300">{t("account.email")}</span>
                  <input className="input mt-1 w-full" type="email" autoComplete="email" value={email} onChange={(e) => setEmail(e.target.value)} />
                </label>
                <Button type="submit" variant="primary" disabled={busy || !email.trim()}>
                  {t("account.sendCode")}
                </Button>
              </form>
            ) : (
              <form className="space-y-3" onSubmit={verify}>
                <p className="text-sm text-zinc-600 dark:text-zinc-400">{t("account.codeSent", { email: sentTo })}</p>
                <label className="block">
                  <span className="text-sm font-medium text-zinc-700 dark:text-zinc-300">{t("account.code")}</span>
                  <input
                    className="input mt-1 block w-40 font-mono tracking-widest"
                    inputMode="numeric"
                    autoComplete="one-time-code"
                    maxLength={6}
                    value={code}
                    onChange={(e) => setCode(e.target.value.replace(/\D/g, ""))}
                  />
                </label>
                <label className="block">
                  <span className="text-sm font-medium text-zinc-700 dark:text-zinc-300">{t("account.deviceName")}</span>
                  <input className="input mt-1 w-full" maxLength={80} value={deviceName} onChange={(e) => setDeviceName(e.target.value)} />
                </label>
                <label className="flex items-start gap-2 text-sm text-zinc-700 dark:text-zinc-300">
                  <input type="checkbox" className="mt-0.5" checked={accept} onChange={(e) => setAccept(e.target.checked)} />
                  <span>
                    {t("legal.accept.before")}{" "}
                    <a href="#/legal/terms" className="text-indigo-600 underline dark:text-indigo-300">
                      {t("legal.terms")}
                    </a>{" "}
                    {t("legal.accept.and")}{" "}
                    <a href="#/legal/privacy" className="text-indigo-600 underline dark:text-indigo-300">
                      {t("legal.privacy")}
                    </a>
                    {t("legal.accept.after")}
                  </span>
                </label>
                <div className="flex gap-2">
                  <Button type="submit" variant="primary" disabled={busy || code.length !== 6 || !deviceName.trim()}>
                    {t("account.signIn")}
                  </Button>
                  <Button type="button" variant="ghost" onClick={() => setSentTo(null)}>
                    {t("account.otherEmail")}
                  </Button>
                </div>
              </form>
            )}
          </CardBody>
        </Card>
      )}

      {status?.signedIn && (
        <Card>
          <CardHeader
            title={t("account.signedInAs", { email: status.email ?? "" })}
            icon={UserRound}
            action={
              <Button size="sm" variant="ghost" icon={LogOut} disabled={busy} onClick={() => void run(async () => setStatus(await core.signOut()))}>
                {t("account.signOut")}
              </Button>
            }
          />
          <CardBody>
            <p className="mb-3 text-sm font-medium text-zinc-700 dark:text-zinc-300">{t("account.devices")}</p>
            <ul className="space-y-2">
              {status.devices.map((device) => (
                <li key={device.id} className="flex items-center justify-between gap-3 rounded-lg border border-zinc-100 px-3 py-2 dark:border-zinc-800">
                  <span className="flex items-center gap-2 text-sm">
                    <MonitorSmartphone className="h-4 w-4 text-zinc-400" />
                    {device.name}
                    {device.id === status.deviceId && <Badge tone="green">{t("account.thisDevice")}</Badge>}
                  </span>
                  {device.id !== status.deviceId && (
                    <Button size="sm" variant="ghost" icon={Trash2} disabled={busy} onClick={() => void run(async () => setStatus(await core.removeDevice(device.id)))}>
                      {t("account.remove")}
                    </Button>
                  )}
                </li>
              ))}
            </ul>
          </CardBody>
        </Card>
      )}

      {status?.signedIn && <WalletCard />}
      {status?.signedIn && <LimitsCard />}
      {status?.signedIn && <DataCard email={status.email ?? ""} onDeleted={setStatus} />}
    </div>
  );
}
