import { CheckCircle2, Code2, ExternalLink, Image as ImageIcon, RefreshCw, Sparkles, TriangleAlert, type LucideIcon } from "lucide-react";
import { useCallback, useEffect, useRef, useState } from "react";
import clsx from "clsx";
import { core, type AiAccount, type ClaudeStatus, type ImageAccount } from "../core";
import { useErrorText, useLanguage } from "../language";
import { Badge, Button, Callout, Card, CardBody, CardHeader } from "../ui";

/** "max_5x" as "Max 5x"; "chatgpt" as "ChatGPT". */
export function planName(raw: string): string {
  if (raw === "chatgpt") return "ChatGPT";
  const words = raw.replace(/_/g, " ").trim();
  return words.charAt(0).toUpperCase() + words.slice(1);
}

const CODE_OPTIONS: AiAccount[] = ["credits", "claude", "codex"];
const IMAGE_OPTIONS: ImageAccount[] = ["credits", "codex"];
type Program = "claude" | "codex";

/** One row of choices: the code AI or the image AI. */
function Choice<T extends string>({
  title,
  icon: Icon,
  options,
  value,
  label,
  sub,
  onChoose,
}: {
  title: string;
  icon: LucideIcon;
  options: T[];
  value: T | null;
  label: (option: T) => string;
  sub: (option: T) => string;
  onChoose: (option: T) => void;
}) {
  return (
    <fieldset className="space-y-2">
      <legend className="mb-2 flex items-center gap-2 text-sm font-semibold text-zinc-900 dark:text-zinc-100">
        <Icon className="h-4 w-4 text-indigo-600 dark:text-indigo-300" />
        {title}
      </legend>
      <div className={clsx("grid gap-2", options.length === 3 ? "sm:grid-cols-3" : "sm:grid-cols-2")}>
        {options.map((option) => (
          <label
            key={option}
            className={clsx(
              "flex cursor-pointer flex-col gap-1 rounded-lg border p-3 text-sm",
              value === option ? "border-indigo-500 bg-indigo-50 dark:bg-indigo-950/40" : "border-zinc-200 hover:border-zinc-300 dark:border-zinc-700 dark:hover:border-zinc-600",
            )}
          >
            <span className="flex items-center gap-2 font-medium text-zinc-900 dark:text-zinc-100">
              <input type="radio" name={title} value={option} checked={value === option} disabled={value === null} onChange={() => onChoose(option)} />
              {label(option)}
            </span>
            <span className="text-xs text-zinc-500 dark:text-zinc-400">{sub(option)}</span>
          </label>
        ))}
      </div>
    </fieldset>
  );
}

/** Whether Claude Code or Codex is installed and signed in here, with what to do if not. */
function ProgramStatus({ program }: { program: Program }) {
  const { t } = useLanguage();
  const errorText = useErrorText();
  const [status, setStatus] = useState<ClaudeStatus | null>(null);
  const [checking, setChecking] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const errorRef = useRef(errorText);
  errorRef.current = errorText;

  // Each check starts the program twice (version, sign-in): only when shown and on "Check again".
  const check = useCallback(() => {
    setChecking(true);
    setStatus(null);
    setError(null);
    (program === "codex" ? core.codexStatus() : core.claudeStatus())
      .then(setStatus, (reason) => setError(errorRef.current(reason)))
      .finally(() => setChecking(false));
  }, [program]);
  useEffect(check, [check]);

  const recheck = (
    <Button size="sm" variant="ghost" icon={RefreshCw} disabled={checking} onClick={check}>
      {t("claude.recheck")}
    </Button>
  );
  return (
    <div className="space-y-2">
      {checking && !status ? (
        <p className="text-sm text-zinc-500">{t(`${program}.checking`)}</p>
      ) : status?.found && status.signedIn ? (
        <div className="flex flex-wrap items-center gap-2">
          <Badge tone="green" icon={CheckCircle2}>
            {t(`${program}.ready`, { version: status.version ?? "", plan: planName(status.plan ?? status.method ?? "") })}
          </Badge>
          {recheck}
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
                  onClick={() => void (program === "codex" ? core.openCodexSetupPage() : core.openClaudeSetupPage()).catch((r) => setError(errorText(r)))}
                >
                  {t(`${program}.install`)}
                </Button>
              )}
              {recheck}
            </div>
          }
        >
          {status?.found ? t(`${program}.signedOut`) : t(`${program}.notFound`)}
        </Callout>
      )}
      <p className="text-xs text-zinc-500 dark:text-zinc-400">{t(`${program}.note`)}</p>
      {error && <p className="text-sm text-red-600 dark:text-red-400">{error}</p>}
    </div>
  );
}

/**
 * Which AI does the work on this computer, chosen separately for the code
 * (PilotBlox credits, or the creator's Claude or ChatGPT plan through Claude
 * Code or Codex) and for the game page images (credits, or the ChatGPT plan;
 * Claude makes no images). Per computer; the status comes from the program
 * itself (found, signed in, plan), never the account's e-mail or credentials.
 */
export function ClaudeAccount() {
  const { t } = useLanguage();
  const errorText = useErrorText();
  const [code, setCode] = useState<AiAccount | null>(null);
  const [images, setImages] = useState<ImageAccount | null>(null);
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    core.aiAccount().then(setCode, () => setCode("credits"));
    core.imageAccount().then(setImages, () => setImages("credits"));
  }, []);

  const chooseCode = async (next: AiAccount) => {
    setError(null);
    try {
      setCode(await core.setAiAccount(next));
    } catch (reason) {
      setError(errorText(reason));
    }
  };
  const chooseImages = async (next: ImageAccount) => {
    setError(null);
    try {
      setImages(await core.setImageAccount(next));
    } catch (reason) {
      setError(errorText(reason));
    }
  };

  // Each program the choices need, checked once even when used for both.
  const programs = [...new Set<Program>([...(code === "claude" || code === "codex" ? [code] : []), ...(images === "codex" ? ["codex" as const] : [])])];
  return (
    <Card>
      <CardHeader title={t("ai.title")} description={t("ai.hint")} icon={Sparkles} />
      <CardBody className="space-y-5">
        <Choice title={t("ai.code.title")} icon={Code2} options={CODE_OPTIONS} value={code} label={(o) => t(`ai.${o}`)} sub={(o) => t(`ai.${o}.sub`)} onChoose={(o) => void chooseCode(o)} />
        <div className="space-y-2">
          <Choice title={t("ai.images.title")} icon={ImageIcon} options={IMAGE_OPTIONS} value={images} label={(o) => t(`ai.${o}`)} sub={(o) => t(`ai.images.${o}.sub`)} onChoose={(o) => void chooseImages(o)} />
          <p className="text-xs text-zinc-500 dark:text-zinc-400">{t("ai.images.noClaude")}</p>
        </div>
        {programs.length > 0 && (
          <div className="space-y-4 border-t border-zinc-200 pt-4 dark:border-zinc-800">
            {programs.map((program) => (
              <ProgramStatus key={program} program={program} />
            ))}
          </div>
        )}
        {error && <p className="text-sm text-red-600 dark:text-red-400">{error}</p>}
      </CardBody>
    </Card>
  );
}
