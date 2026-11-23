import { CheckCircle2, ExternalLink, RefreshCw, Sparkles, TriangleAlert } from "lucide-react";
import { useCallback, useEffect, useRef, useState } from "react";
import clsx from "clsx";
import { core, type AiAccount, type ClaudeStatus } from "../core";
import { useErrorText, useLanguage } from "../language";
import { Badge, Button, Callout, Card, CardBody, CardHeader } from "../ui";

/** "max_5x" as "Max 5x"; "chatgpt" as "ChatGPT". */
export function planName(raw: string): string {
  if (raw === "chatgpt") return "ChatGPT";
  const words = raw.replace(/_/g, " ").trim();
  return words.charAt(0).toUpperCase() + words.slice(1);
}

const OPTIONS: AiAccount[] = ["credits", "claude", "codex"];

/**
 * Who does the agent's work on this computer: PilotBlox credits, or an AI
 * plan the creator already pays for (Claude Code or Codex, installed and
 * signed in here). The choice is per computer; the status comes from the
 * program itself (found, signed in, plan), never the account's e-mail or
 * credentials.
 */
export function ClaudeAccount() {
  const { t } = useLanguage();
  const errorText = useErrorText();
  const [account, setAccount] = useState<AiAccount | null>(null);
  const [status, setStatus] = useState<ClaudeStatus | null>(null);
  const [checking, setChecking] = useState(false);
  const [error, setError] = useState<string | null>(null);

  // Each check starts the program twice (version, sign-in): only when the choice changes and on "Check again".
  const errorRef = useRef(errorText);
  errorRef.current = errorText;
  const check = useCallback((which: AiAccount) => {
    if (which === "credits") {
      setStatus(null);
      return;
    }
    setChecking(true);
    setStatus(null);
    (which === "codex" ? core.codexStatus() : core.claudeStatus())
      .then(setStatus, (reason) => setError(errorRef.current(reason)))
      .finally(() => setChecking(false));
  }, []);

  useEffect(() => {
    core.aiAccount().then(
      (which) => {
        setAccount(which);
        check(which);
      },
      () => setAccount("credits"),
    );
  }, [check]);

  const choose = async (next: AiAccount) => {
    setError(null);
    try {
      const saved = await core.setAiAccount(next);
      setAccount(saved);
      check(saved);
    } catch (reason) {
      setError(errorText(reason));
    }
  };

  const own = account === "claude" || account === "codex";
  const prefix = account === "codex" ? "codex" : "claude";
  const ready = status?.found && status.signedIn;
  return (
    <Card>
      <CardHeader title={t("ai.title")} description={t("ai.hint")} icon={Sparkles} />
      <CardBody className="space-y-4">
        <div role="radiogroup" aria-label={t("ai.title")} className="grid gap-2 sm:grid-cols-3">
          {OPTIONS.map((option) => (
            <label
              key={option}
              className={clsx(
                "flex cursor-pointer flex-col gap-1 rounded-lg border p-3 text-sm",
                account === option ? "border-indigo-500 bg-indigo-50 dark:bg-indigo-950/40" : "border-zinc-200 hover:border-zinc-300 dark:border-zinc-700 dark:hover:border-zinc-600",
              )}
            >
              <span className="flex items-center gap-2 font-medium text-zinc-900 dark:text-zinc-100">
                <input type="radio" name="ai-account" value={option} checked={account === option} disabled={account === null} onChange={() => void choose(option)} />
                {t(`ai.${option}`)}
              </span>
              <span className="text-xs text-zinc-500 dark:text-zinc-400">{t(`ai.${option}.sub`)}</span>
            </label>
          ))}
        </div>

        {own &&
          (checking && !status ? (
            <p className="text-sm text-zinc-500">{t(`${prefix}.checking`)}</p>
          ) : ready ? (
            <div className="flex flex-wrap items-center gap-2">
              <Badge tone="green" icon={CheckCircle2}>
                {t(`${prefix}.ready`, { version: status.version ?? "", plan: planName(status.plan ?? status.method ?? "") })}
              </Badge>
              <Button size="sm" variant="ghost" icon={RefreshCw} disabled={checking} onClick={() => check(account)}>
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
                    <Button
                      size="sm"
                      icon={ExternalLink}
                      onClick={() => void (account === "codex" ? core.openCodexSetupPage() : core.openClaudeSetupPage()).catch((r) => setError(errorText(r)))}
                    >
                      {t(`${prefix}.install`)}
                    </Button>
                  )}
                  <Button size="sm" variant="ghost" icon={RefreshCw} disabled={checking} onClick={() => check(account)}>
                    {t("claude.recheck")}
                  </Button>
                </div>
              }
            >
              {status?.found ? t(`${prefix}.signedOut`) : t(`${prefix}.notFound`)}
            </Callout>
          ))}

        {own && <p className="text-xs text-zinc-500 dark:text-zinc-400">{t(`${prefix}.note`)}</p>}
        {error && <p className="text-sm text-red-600 dark:text-red-400">{error}</p>}
      </CardBody>
    </Card>
  );
}
