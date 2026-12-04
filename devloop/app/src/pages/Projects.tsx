import { open } from "@tauri-apps/plugin-dialog";
import clsx from "clsx";
import { AlertTriangle, ArrowRight, Check, ChevronRight, ExternalLink, FolderOpen, FolderPlus, Gamepad2, GitBranch, KeyRound, Lightbulb, Plus, Trash2, UserRound, type LucideIcon } from "lucide-react";
import { useCallback, useEffect, useState, type FormEvent } from "react";
import { STEP_ICON } from "../components/stepIcons";
import { confirmed } from "../confirm";
import { core, type ProjectRow } from "../core";
import { clearIdea, pendingIdea, type IdeaBrief } from "../handoff";
import { useJourney } from "../journey";
import { useErrorText, useLanguage } from "../language";
import { JOURNEY, projectHref, settingsHref, stepHref } from "../routes";
import { Badge, Button, Callout, Card, CardBody, CardHeader, EmptyState, LinkButton, PageHeader, Skeleton } from "../ui";

/** Asks the system for a folder; null when cancelled or outside the app. */
async function pickFolder(): Promise<string | null> {
  try {
    const chosen = await open({ directory: true, multiple: false });
    return typeof chosen === "string" ? chosen : null;
  } catch {
    return null;
  }
}

function FolderField({ label, value, onChange }: { label: string; value: string; onChange: (value: string) => void }) {
  const { t } = useLanguage();
  return (
    <label className="block">
      <span className="text-sm font-medium text-zinc-700 dark:text-zinc-300">{label}</span>
      <div className="mt-1 flex gap-2">
        <input className="input flex-1" value={value} onChange={(e) => onChange(e.target.value)} spellCheck={false} />
        <Button
          type="button"
          icon={FolderOpen}
          onClick={async () => {
            const folder = await pickFolder();
            if (folder) onChange(folder);
          }}
        >
          {t("projects.choose")}
        </Button>
      </div>
    </label>
  );
}

/** The repository name GitHub will get: the project's folder name (lowercase letters, digits and dashes, as the core makes it). */
export function repoName(name: string): string {
  const folder = name
    .trim()
    .toLowerCase()
    .replace(/[^a-z0-9]+/g, "-")
    .replace(/^-+|-+$/g, "")
    .slice(0, 50)
    .replace(/-+$/, "");
  return folder || "roblox-game";
}

/**
 * Optional, at creation: a private GitHub repository for the game. Asks for
 * the access token here when none is saved on this computer.
 */
function GithubOption({ name, on, onToggle, tokenSaved, secret, onSecret }: { name: string; on: boolean; onToggle: (on: boolean) => void; tokenSaved: boolean | null; secret: string; onSecret: (s: string) => void }) {
  const { t } = useLanguage();
  return (
    <div className="rounded-xl border border-zinc-200 px-4 py-3 dark:border-zinc-800">
      <label className="flex cursor-pointer items-start gap-3">
        <input type="checkbox" className="mt-1 h-4 w-4 accent-indigo-600" checked={on} onChange={(e) => onToggle(e.target.checked)} />
        <span className="min-w-0">
          <span className="flex items-center gap-2 text-sm font-medium text-zinc-800 dark:text-zinc-200">
            <GitBranch className="h-4 w-4 text-indigo-500" />
            {t("projects.github.title")}
          </span>
          <span className="mt-0.5 block text-sm text-zinc-500">{t("projects.github.hint", { repo: repoName(name) })}</span>
        </span>
      </label>
      {on && tokenSaved === false && (
        <div className="mt-3 space-y-2 border-t border-zinc-100 pt-3 dark:border-zinc-800">
          <p className="text-sm text-zinc-600 dark:text-zinc-400">{t("projects.github.needToken")}</p>
          <div className="flex flex-col gap-2 sm:flex-row">
            <input className="input flex-1 font-mono" type="password" autoComplete="off" spellCheck={false} placeholder={t("projects.github.tokenPlaceholder")} value={secret} onChange={(e) => onSecret(e.target.value)} />
            <Button type="button" icon={ExternalLink} onClick={() => void core.openGithubTokenPage().catch(() => undefined)}>
              {t("projects.github.makeToken")}
            </Button>
          </div>
          <p className="text-xs text-zinc-500">{t("projects.github.tokenSafe")}</p>
        </div>
      )}
      {on && tokenSaved === true && <p className="mt-2 text-xs text-emerald-600 dark:text-emerald-400">{t("projects.github.tokenReady")}</p>}
    </div>
  );
}

function NewProjectForm({ idea, onDone }: { idea: IdeaBrief | null; onDone: () => void }) {
  const { t } = useLanguage();
  const errorText = useErrorText();
  const [mode, setMode] = useState<"create" | "add">("create");
  const [name, setName] = useState(idea?.title ?? "");
  const [folder, setFolder] = useState("");
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  // Optional GitHub repository: off unless the creator asks for it.
  const [github, setGithub] = useState(false);
  const [tokenSaved, setTokenSaved] = useState<boolean | null>(null);
  const [secret, setSecret] = useState("");
  // The game was created but its repository was not: the way on.
  const [made, setMade] = useState<{ path: string; stage: "build" | "overview" } | null>(null);
  // New games go to Documents/PilotBlox unless the creator picks another folder.
  useEffect(() => {
    if (mode !== "create") return;
    core.defaultGamesFolder().then((dir) => dir && setFolder((current) => current || dir), () => undefined);
  }, [mode]);

  const toggleGithub = (on: boolean) => {
    setGithub(on);
    if (on && tokenSaved === null) core.gitTokenStatus().then((s) => setTokenSaved(s.saved), () => setTokenSaved(false));
  };

  const open = (path: string, stage: "build" | "overview") => {
    window.location.hash = projectHref(path, stage);
    onDone();
  };

  const submit = async (event: FormEvent) => {
    event.preventDefault();
    setBusy(true);
    setError(null);
    const withRepo = mode === "create" && github;
    try {
      // The token first: a wrong one stops here, before anything is created.
      if (withRepo && tokenSaved === false) {
        if (!secret.trim()) throw Object.assign(new Error("no token"), { code: "no_git_token" });
        await core.saveGitToken(secret.trim());
        setTokenSaved(true);
        setSecret("");
      }
      const project = mode === "create" ? await core.createProject(folder, name) : await core.addProject(folder);
      // A game born from an idea opens on Build with the first request written.
      if (idea && mode === "create") idea.handTo(project.path);
      const stage = idea && mode === "create" ? "build" : "overview";
      if (withRepo) {
        try {
          await core.createGithubRepo(project.path);
        } catch (reason) {
          // The game exists; only the repository failed: say so and offer to open it.
          setMade({ path: project.path, stage });
          setError(t("projects.github.failed", { reason: errorText(reason) }));
          return;
        }
      }
      open(project.path, stage);
    } catch (reason) {
      setError(errorText(reason));
    } finally {
      setBusy(false);
    }
  };

  return (
    <Card>
      <CardHeader
        title={mode === "create" ? t("projects.new") : t("projects.add")}
        description={mode === "create" ? t("projects.newHint") : t("projects.addHint")}
        icon={mode === "create" ? Plus : FolderPlus}
        action={
          <Button size="sm" variant="ghost" onClick={() => setMode(mode === "create" ? "add" : "create")}>
            {mode === "create" ? t("projects.add") : t("projects.new")}
          </Button>
        }
      />
      <CardBody>
        <form className="space-y-4" onSubmit={submit}>
          {idea && mode === "create" && <Callout icon={Lightbulb}>{t("projects.fromIdea", { title: idea.title })}</Callout>}
          {mode === "create" && (
            <label className="block">
              <span className="text-sm font-medium text-zinc-700 dark:text-zinc-300">{t("projects.name")}</span>
              <input className="input mt-1 w-full" value={name} onChange={(e) => setName(e.target.value)} maxLength={80} autoFocus />
            </label>
          )}
          <FolderField label={mode === "create" ? t("projects.parent") : t("projects.folder")} value={folder} onChange={setFolder} />
          {mode === "create" && <GithubOption name={name} on={github} onToggle={toggleGithub} tokenSaved={tokenSaved} secret={secret} onSecret={setSecret} />}
          {error && <p className="text-sm text-red-600 dark:text-red-400">{error}</p>}
          <div className="flex justify-end gap-2">
            {made ? (
              <Button type="button" variant="primary" icon={ArrowRight} onClick={() => open(made.path, made.stage)}>
                {t("projects.github.openGame")}
              </Button>
            ) : (
              <>
                <Button type="button" variant="ghost" onClick={onDone}>
                  {t("common.cancel")}
                </Button>
                <Button type="submit" variant="primary" disabled={busy || !folder.trim() || (mode === "create" && !name.trim()) || (mode === "create" && github && tokenSaved === false && !secret.trim())}>
                  {busy && github && mode === "create" ? t("projects.github.creating") : mode === "create" ? t("projects.create") : t("projects.addButton")}
                </Button>
              </>
            )}
          </div>
        </form>
      </CardBody>
    </Card>
  );
}

/** The whole path in one strip, for someone who has not made a game yet. */
function JourneyStrip() {
  const { t } = useLanguage();
  return (
    <Card>
      <CardHeader title={t("home.how")} description={t("home.howHint")} />
      <ol className="grid grid-cols-1 gap-px overflow-hidden rounded-b-xl bg-zinc-100 sm:grid-cols-2 lg:grid-cols-3 dark:bg-zinc-800">
        {JOURNEY.map((step, index) => {
          const Icon = STEP_ICON[step];
          return (
            <li key={step} className="flex gap-3 bg-white p-5 dark:bg-zinc-900">
              <span className="flex h-9 w-9 shrink-0 items-center justify-center rounded-lg bg-indigo-50 text-indigo-700 dark:bg-indigo-500/10 dark:text-indigo-300">
                <Icon className="h-4 w-4" />
              </span>
              <div>
                <p className="text-sm font-semibold text-zinc-900 dark:text-zinc-100">
                  <span className="mr-1.5 tabular-nums text-zinc-400">{index + 1}</span>
                  {t(`journey.${step}.title`)}
                </p>
                <p className="mt-1 text-sm leading-relaxed text-zinc-500 dark:text-zinc-400">{t(`journey.${step}.what`)}</p>
              </div>
            </li>
          );
        })}
      </ol>
    </Card>
  );
}

function SetupRow({ done, icon: Icon, title, why, action }: { done: boolean; icon: LucideIcon; title: string; why: string; action: React.ReactNode }) {
  return (
    <li className="flex flex-wrap items-center gap-4 px-5 py-3.5">
      <span className={clsx("flex h-9 w-9 shrink-0 items-center justify-center rounded-full", done ? "bg-emerald-50 text-emerald-600 dark:bg-emerald-500/10 dark:text-emerald-400" : "bg-zinc-100 text-zinc-500 dark:bg-zinc-800 dark:text-zinc-400")}>
        {done ? <Check className="h-4 w-4" strokeWidth={3} /> : <Icon className="h-4 w-4" />}
      </span>
      <div className="min-w-0 flex-1">
        <p className={clsx("text-sm font-medium", done ? "text-zinc-500 line-through dark:text-zinc-500" : "text-zinc-900 dark:text-zinc-100")}>{title}</p>
        {!done && <p className="mt-0.5 text-sm text-zinc-500 dark:text-zinc-400">{why}</p>}
      </div>
      {!done && action}
    </li>
  );
}

/** First steps, shown until the three are done. */
function Setup({ signedIn, keySaved, hasGame, onNew }: { signedIn: boolean; keySaved: boolean; hasGame: boolean; onNew: () => void }) {
  const { t } = useLanguage();
  return (
    <Card>
      <CardHeader title={t("setup.title")} description={t("setup.hint")} />
      <ol className="divide-y divide-zinc-100 dark:divide-zinc-800">
        <SetupRow done={signedIn} icon={UserRound} title={t("setup.account.title")} why={t("setup.account.why")} action={<LinkButton href={settingsHref("account")} variant="primary" size="sm">{t("setup.account.action")}</LinkButton>} />
        <SetupRow done={keySaved} icon={KeyRound} title={t("setup.key.title")} why={t("setup.key.why")} action={<LinkButton href={settingsHref("key")} variant={signedIn ? "primary" : "secondary"} size="sm">{t("setup.key.action")}</LinkButton>} />
        <SetupRow
          done={hasGame}
          icon={Gamepad2}
          title={t("setup.game.title")}
          why={t("setup.game.why")}
          action={
            <div className="flex gap-2">
              <LinkButton href="#/ideas" size="sm" icon={Lightbulb}>
                {t("setup.game.idea")}
              </LinkButton>
              <Button size="sm" variant={signedIn && keySaved ? "primary" : "secondary"} icon={Plus} onClick={onNew}>
                {t("projects.new")}
              </Button>
            </div>
          }
        />
      </ol>
    </Card>
  );
}

/** One game: how far along the journey it is and what to do next. */
function GameCard({ row, onForget }: { row: ProjectRow; onForget: () => void }) {
  const { t } = useLanguage();
  const { journey } = useJourney(row.path);
  const next = journey?.next ?? null;
  return (
    <Card className="flex flex-col">
      <div className="flex items-start gap-3 px-5 pt-4">
        <span className="flex h-10 w-10 shrink-0 items-center justify-center rounded-xl bg-indigo-600 text-white">
          <Gamepad2 className="h-5 w-5" />
        </span>
        <a href={row.exists ? projectHref(row.path) : undefined} className="focus-ring min-w-0 flex-1 rounded-lg">
          <p className="truncate font-semibold text-zinc-900 dark:text-zinc-50">{row.name}</p>
          <p className="truncate text-xs text-zinc-500 dark:text-zinc-400" title={row.path}>
            {row.path}
          </p>
        </a>
        <Button size="sm" variant="ghost" icon={Trash2} title={t("projects.forgetHint")} aria-label={t("projects.forget")} onClick={onForget} />
      </div>
      <div className="flex-1 space-y-3 px-5 py-4">
        {!row.exists ? (
          <Badge tone="red">{t("projects.missing")}</Badge>
        ) : (
          <>
            <div className="flex items-center gap-1.5" aria-hidden>
              {JOURNEY.map((step, index) => {
                const state = journey?.steps[index].state;
                return <span key={step} className={clsx("h-1.5 flex-1 rounded-full", state === "done" ? "bg-emerald-500" : state === "next" || state === "progress" ? "bg-brand-yellow" : "bg-zinc-200 dark:bg-zinc-700")} />;
              })}
            </div>
            <p className="text-sm text-zinc-600 dark:text-zinc-400">
              {!journey ? t("common.loading") : next ? t("home.nextStep", { n: JOURNEY.indexOf(next) + 1, step: t(`journey.${next}.title`) }) : t("overview.allDone")}
            </p>
          </>
        )}
      </div>
      {row.exists && (
        <div className="flex items-center justify-between gap-2 border-t border-zinc-100 px-5 py-3 dark:border-zinc-800">
          <a href={projectHref(row.path)} className="focus-ring inline-flex items-center gap-1 rounded text-sm text-zinc-600 hover:text-zinc-900 dark:text-zinc-400 dark:hover:text-zinc-100">
            {t("overview.title")}
            <ChevronRight className="h-3.5 w-3.5" />
          </a>
          {next && (
            <LinkButton href={stepHref(row.path, next)} variant="primary" size="sm" trailing={ArrowRight}>
              {t(`journey.${next}.title`)}
            </LinkButton>
          )}
        </div>
      )}
    </Card>
  );
}

export function Projects({ create, onChanged }: { create: boolean; onChanged: () => void }) {
  const { t } = useLanguage();
  const errorText = useErrorText();
  const [rows, setRows] = useState<ProjectRow[] | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [idea, setIdea] = useState<IdeaBrief | null>(null);
  const [adding, setAdding] = useState(create);
  const [setup, setSetup] = useState<{ signedIn: boolean; keySaved: boolean } | null>(null);

  const load = useCallback(async () => {
    setError(null);
    try {
      setRows(await core.listProjects());
    } catch (reason) {
      setError(errorText(reason));
    }
    // errorText changes with the language only
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);

  useEffect(() => {
    void load();
    Promise.all([core.accountStatus().catch(() => null), core.keyStatus().catch(() => null)]).then(([account, key]) => setSetup({ signedIn: Boolean(account?.signedIn), keySaved: Boolean(key?.saved) }));
  }, [load]);

  // "#/new" (the sidebar, or an idea being turned into a game) opens the form.
  useEffect(() => {
    if (!create) return;
    setIdea(pendingIdea());
    setAdding(true);
  }, [create]);

  const closeForm = () => {
    setAdding(false);
    setIdea(null);
    clearIdea();
    // After "Create game" the form already opened the new game: only a cancel goes back home.
    if (create && window.location.hash.startsWith("#/new")) window.location.hash = "#/";
    void load();
    onChanged();
  };

  const forget = async (row: ProjectRow) => {
    try {
      if (!(await confirmed(`${t("projects.forgetConfirm", { name: row.name })}\n\n${t("projects.forgetHint")}`))) return;
      await core.forgetProject(row.path);
      await load();
      onChanged();
    } catch (reason) {
      setError(errorText(reason));
    }
  };

  const ready = rows !== null && setup !== null;
  const setupDone = ready && setup.signedIn && setup.keySaved && rows.length > 0;

  return (
    <div className="space-y-6">
      <PageHeader
        title={t("home.title")}
        description={t("app.tagline")}
        actions={
          !adding && (
            <>
              <LinkButton href="#/ideas" icon={Lightbulb}>
                {t("nav.ideas")}
              </LinkButton>
              <Button variant="primary" icon={Plus} onClick={() => setAdding(true)}>
                {t("projects.new")}
              </Button>
            </>
          )
        }
      />
      {adding && <NewProjectForm key={idea?.title ?? "blank"} idea={idea} onDone={closeForm} />}
      {error && (
        <Card>
          <EmptyState icon={AlertTriangle} title={error}>
            <Button size="sm" onClick={() => void load()}>
              {t("common.retry")}
            </Button>
          </EmptyState>
        </Card>
      )}
      {!ready && !error && <Skeleton className="h-40" />}
      {ready && !setupDone && <Setup signedIn={setup.signedIn} keySaved={setup.keySaved} hasGame={rows.length > 0} onNew={() => setAdding(true)} />}
      {rows && rows.length > 0 && (
        <div className="grid grid-cols-1 gap-4 md:grid-cols-2">
          {rows.map((row) => (
            <GameCard key={row.path} row={row} onForget={() => void forget(row)} />
          ))}
        </div>
      )}
      {ready && <JourneyStrip />}
    </div>
  );
}
