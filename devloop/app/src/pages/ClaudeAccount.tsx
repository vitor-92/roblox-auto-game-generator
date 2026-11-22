import { CheckCircle2, ExternalLink, RefreshCw, Sparkles, TriangleAlert } from "lucide-react";
import { useCallback, useEffect, useRef, useState } from "react";
import { core, type ClaudeStatus } from "../core";
import { useErrorText, useLanguage } from "../language";
import { Badge, Button, Callout, Card, CardBody, CardHeader } from "../ui";

/** "max_5x" as "Max 5x". */
export function planName(raw: string): string {
  const words = raw.replace(/_/g, " ").trim();
  return words.charAt(0).toUpperCase() + words.slice(1);
}

/**
 * Runs on the creator's own Claude account: PilotBlox runs Claude Code,
 * installed and signed in on this computer, instead of spending credits.
 * The switch is per computer; the status comes from Claude Code itself
 * (found, signed in, plan), never the account's e-mail or credentials.
 */
export function ClaudeAccount() {
  const { t } = useLanguage();
  const errorText = useErrorText();
  const [on, setOn] = useState<boolean | null>(null);
  const [status, setStatus] = useState<ClaudeStatus | null>(null);
  const [checking, setChecking] = useState(false);
  const [error, setError] = useState<string | null>(null);

  // Each check starts Claude Code twice (version, sign-in): only on opening and on "Check again".
  const errorRef = useRef(errorText);
  errorRef.current = errorText;
  const check = useCallback(() => {
    setChecking(true);
    core
      .claudeStatus()
      .then(setStatus, (reason) => setError(errorRef.current(reason)))
      .finally(() => setChecking(false));
  }, []);

  useEffect(() => {
    core.ownClaudeOn().then(setOn, () => setOn(false));
    check();
  }, [check]);

  const toggle = async (next: boolean) => {
    setError(null);
    try {
      setOn(await core.setOwnClaude(next));
    } catch (reason) {
      setError(errorText(reason));
    }
  };

  const ready = status?.found && status.signedIn;
  return (
    <Card>
      <CardHeader title={t("claude.title")} description={t("claude.hint")} icon={Sparkles} />
      <CardBody className="space-y-4">
        <label className="flex items-center justify-between gap-4 text-sm font-medium text-zinc-800 dark:text-zinc-200">
          {t("claude.toggle")}
          <input type="checkbox" className="h-4 w-4" checked={on === true} disabled={on === null} onChange={(e) => void toggle(e.target.checked)} />
        </label>
        <p className="text-sm text-zinc-600 dark:text-zinc-400">{on ? t("claude.on") : t("claude.off")}</p>

        {checking && !status ? (
          <p className="text-sm text-zinc-500">{t("claude.checking")}</p>
        ) : ready ? (
          <div className="flex flex-wrap items-center gap-2">
            <Badge tone="green" icon={CheckCircle2}>
              {t("claude.ready", { version: status.version ?? "", plan: planName(status.plan ?? status.method ?? "") })}
            </Badge>
            <Button size="sm" variant="ghost" icon={RefreshCw} disabled={checking} onClick={check}>
              {t("claude.recheck")}
            </Button>
          </div>
        ) : (
          <Callout
            tone="amber"
            icon={TriangleAlert}
            action={
              <div className="flex flex-wrap gap-2">
                {!status?.found && (
                  <Button size="sm" icon={ExternalLink} onClick={() => void core.openClaudeSetupPage().catch((r) => setError(errorText(r)))}>
                    {t("claude.install")}
                  </Button>
                )}
                <Button size="sm" variant="ghost" icon={RefreshCw} disabled={checking} onClick={check}>
                  {t("claude.recheck")}
                </Button>
              </div>
            }
          >
            {status?.found ? t("claude.signedOut") : t("claude.notFound")}
          </Callout>
        )}

        <p className="text-xs text-zinc-500 dark:text-zinc-400">{t("claude.note")}</p>
        {error && <p className="text-sm text-red-600 dark:text-red-400">{error}</p>}
      </CardBody>
    </Card>
  );
}
