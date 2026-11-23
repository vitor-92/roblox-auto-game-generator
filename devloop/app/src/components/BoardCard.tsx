import clsx from "clsx";
import {
  Archive,
  ArchiveRestore,
  ArrowDown,
  ArrowLeft,
  ArrowRight,
  ArrowUp,
  CalendarClock,
  Check,
  KanbanSquare,
  Loader2,
  Lock,
  Pencil,
  Play,
  Plus,
  RotateCcw,
  Search,
  Sparkles,
  Square,
  Star,
  Trash2,
  Undo2,
  User,
} from "lucide-react";
import { useCallback, useEffect, useState, type FormEvent } from "react";
import {
  addCard,
  archiveCard,
  BoardError,
  COLUMNS,
  editCard,
  emptyBoard,
  markHumanDone,
  moveCard,
  removeCard,
  reorderCard,
  runnable,
  toggleNext,
  undoneCard,
  unpublished,
  type Board,
  type Card as BoardCardItem,
  type CardSize,
  type Column,
} from "../board";
import { boardRunner, changeBoard, loadBoard, type RunnerState } from "../boardRunner";
import { confirmed } from "../confirm";
import { parseAudience, type Audience } from "../audience";
import { core, type CardDraft } from "../core";
import { useErrorText, useLanguage } from "../language";
import { readConcept } from "../notebook";
import { projectHref } from "../routes";
import { Badge, Button, Card, CardBody, CardHeader, LinkButton, type Tone } from "../ui";

const COLUMN_TONE: Record<Column, string> = {
  backlog: "border-zinc-200 dark:border-zinc-800",
  todo: "border-indigo-200 dark:border-indigo-500/30",
  doing: "border-sky-200 dark:border-sky-500/30",
  blocked: "border-amber-200 dark:border-amber-500/30",
  done: "border-emerald-200 dark:border-emerald-500/30",
};
/** Why a card is blocked, when the app knows the reason's kind. */
const BLOCKED_CODES = ["checks_failed", "needs_you", "interrupted", "claude_limit", "codex_limit", "no_credits", "daily_limit", "monthly_limit", "max_iterations", "failed"] as const;
type BlockedCode = (typeof BLOCKED_CODES)[number];
const SOURCE_TONE: Record<BoardCardItem["source"], Tone> = { ai_code: "blue", ai_numbers: "violet", ai_player: "green", you: "neutral", roadmap: "neutral" };

/** The runner's state, kept in step with the screen. */
function useRunner(): RunnerState {
  const [state, setState] = useState<RunnerState>(boardRunner.state);
  useEffect(() => boardRunner.subscribe(setState), []);
  return state;
}

/** Writes a card (new or edited), with "Improve" rewriting it as a task for one work cycle. */
function CardForm({
  path,
  audience,
  start,
  allowColumn,
  onSave,
  onCancel,
}: {
  path: string;
  audience: string;
  start?: BoardCardItem;
  allowColumn: boolean;
  onSave: (fields: { title: string; detail: string; why: string; size: CardSize; human: boolean }, column: "backlog" | "todo") => Promise<void>;
  onCancel: () => void;
}) {
  const { t, language } = useLanguage();
  const errorText = useErrorText();
  const [title, setTitle] = useState(start?.title ?? "");
  const [detail, setDetail] = useState(start?.detail ?? "");
  const [why, setWhy] = useState(start?.why ?? "");
  const [size, setSize] = useState<CardSize>(start?.size ?? "M");
  const [human, setHuman] = useState(start?.human ?? false);
  const [column, setColumn] = useState<"backlog" | "todo">("backlog");
  const [proposal, setProposal] = useState<CardDraft | null>(null);
  const [polishing, setPolishing] = useState(false);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);

  const polish = async () => {
    setPolishing(true);
    setError(null);
    setProposal(null);
    try {
      const idea = readConcept(path).idea;
      const game = idea ? `${idea.title}: ${idea.pitch}` : "";
      const { jobId } = await core.polishCard([title, detail].filter(Boolean).join("\n"), game, audience, language);
      for (;;) {
        await new Promise((r) => setTimeout(r, 1200));
        const job = await core.polishJob(jobId);
        if (job.stage === "done" && job.idea) {
          setProposal(job.idea);
          break;
        }
        if (job.stage === "failed") throw job.error ?? { code: "failed", message: "" };
      }
    } catch (reason) {
      setError(errorText(reason));
    } finally {
      setPolishing(false);
    }
  };

  const accept = (draft: CardDraft) => {
    setTitle(draft.title);
    setDetail(draft.detail);
    setWhy(draft.why);
    setSize(draft.size);
    setHuman(draft.human);
    setProposal(null);
  };

  const save = async (event: FormEvent) => {
    event.preventDefault();
    setBusy(true);
    setError(null);
    try {
      await onSave({ title: title.trim(), detail: detail.trim(), why: why.trim(), size, human }, column);
      if (!start) {
        setTitle("");
        setDetail("");
        setWhy("");
        setSize("M");
        setHuman(false);
        setProposal(null);
      }
    } catch (reason) {
      setError(errorText(reason));
    } finally {
      setBusy(false);
    }
  };

  return (
    <form onSubmit={(event) => void save(event)} className="space-y-3 rounded-lg border border-indigo-200 bg-indigo-50/40 p-3 dark:border-indigo-500/30 dark:bg-indigo-500/5">
      <input className="input w-full" maxLength={160} placeholder={t("board.form.title")} value={title} onChange={(e) => setTitle(e.target.value)} autoFocus />
      <textarea className="input min-h-20 w-full" maxLength={3000} placeholder={t("board.form.detail")} value={detail} onChange={(e) => setDetail(e.target.value)} />
      <input className="input w-full" maxLength={600} placeholder={t("board.form.why")} value={why} onChange={(e) => setWhy(e.target.value)} />
      <div className="flex flex-wrap items-center gap-3 text-sm">
        <label className="flex items-center gap-1.5">
          {t("board.form.size")}
          <select className="input py-1" value={size} onChange={(e) => setSize(e.target.value as CardSize)}>
            {(["S", "M", "L"] as const).map((s) => (
              <option key={s} value={s}>
                {t(`board.size.${s}`)}
              </option>
            ))}
          </select>
        </label>
        <label className="flex items-center gap-1.5">
          <input type="checkbox" checked={human} onChange={(e) => setHuman(e.target.checked)} />
          {t("board.form.human")}
        </label>
        {allowColumn && (
          <label className="flex items-center gap-1.5">
            {t("board.form.column")}
            <select className="input py-1" value={column} onChange={(e) => setColumn(e.target.value as "backlog" | "todo")}>
              <option value="backlog">{t("board.column.backlog")}</option>
              <option value="todo">{t("board.column.todo")}</option>
            </select>
          </label>
        )}
      </div>
      {proposal && (
        <div className="space-y-1.5 rounded-lg border border-emerald-200 bg-white p-3 text-sm dark:border-emerald-500/30 dark:bg-zinc-900">
          <p className="text-xs font-semibold uppercase tracking-wide text-emerald-700 dark:text-emerald-300">{t("board.polish.proposal")}</p>
          <p className="font-semibold text-zinc-900 dark:text-zinc-100">{proposal.title}</p>
          <p className="text-zinc-700 dark:text-zinc-300">{proposal.detail}</p>
          {proposal.why && <p className="text-xs text-zinc-500">{proposal.why}</p>}
          <div className="flex flex-wrap gap-2 pt-1">
            <Badge>{t(`board.size.${proposal.size}`)}</Badge>
            {proposal.human && <Badge tone="amber">{t("board.human")}</Badge>}
            <Button type="button" size="sm" variant="primary" icon={Check} onClick={() => accept(proposal)}>
              {t("board.polish.accept")}
            </Button>
            <Button type="button" size="sm" variant="ghost" onClick={() => setProposal(null)}>
              {t("board.polish.keep")}
            </Button>
          </div>
        </div>
      )}
      {error && <p className="text-sm text-red-600 dark:text-red-400">{error}</p>}
      <div className="flex flex-wrap items-center gap-2">
        <Button type="button" icon={polishing ? Loader2 : Sparkles} disabled={polishing || busy || !(title.trim() || detail.trim())} onClick={() => void polish()}>
          {polishing ? t("board.polish.working") : t("board.polish.button")}
        </Button>
        <span className="flex-1" />
        <Button type="button" variant="ghost" onClick={onCancel}>
          {t("common.cancel")}
        </Button>
        <Button type="submit" variant="primary" disabled={busy || polishing || !title.trim()}>
          {t("board.form.save")}
        </Button>
      </div>
    </form>
  );
}

/** When the board runs by itself: days, time, how many cards, all of To do or the picked ones. */
function ScheduleEditor({ board, onSave }: { board: Board; onSave: (schedule: Board["schedule"]) => Promise<void> }) {
  const { t, language } = useLanguage();
  const [draft, setDraft] = useState(board.schedule);
  const [saved, setSaved] = useState(false);
  const pad = (n: number) => String(n).padStart(2, "0");
  const days = Array.from({ length: 7 }, (_, d) => new Intl.DateTimeFormat(language, { weekday: "short" }).format(new Date(2026, 10, 22 + d, 12)));
  const picked = runnable(board, "picked").length;

  return (
    <div className="space-y-3 rounded-lg border border-zinc-200 p-3 text-sm dark:border-zinc-800">
      <label className="flex items-center gap-2 font-medium text-zinc-800 dark:text-zinc-200">
        <input type="checkbox" checked={draft.enabled} onChange={(e) => setDraft({ ...draft, enabled: e.target.checked })} />
        {t("board.schedule.enabled")}
      </label>
      <div className="flex flex-wrap items-center gap-2">
        {days.map((name, d) => (
          <label key={d} className={clsx("flex cursor-pointer items-center gap-1 rounded-md px-2 py-1 ring-1", draft.days.includes(d) ? "bg-indigo-50 ring-indigo-300 dark:bg-indigo-500/10" : "ring-zinc-200 dark:ring-zinc-700")}>
            <input
              type="checkbox"
              className="sr-only"
              checked={draft.days.includes(d)}
              onChange={(e) => setDraft({ ...draft, days: e.target.checked ? [...draft.days, d].sort() : draft.days.filter((x) => x !== d) })}
            />
            {name}
          </label>
        ))}
        <input
          className="input w-32 py-1"
          type="time"
          value={`${pad(draft.hour)}:${pad(draft.minute)}`}
          onChange={(e) => {
            const [hour, minute] = e.target.value.split(":").map(Number);
            if (Number.isInteger(hour) && Number.isInteger(minute)) setDraft({ ...draft, hour, minute });
          }}
          aria-label={t("schedule.time")}
        />
      </div>
      <div className="flex flex-wrap items-center gap-3">
        <label className="flex items-center gap-1.5">
          {t("board.schedule.max")}
          <input className="input w-16 py-1" type="number" min={1} max={20} value={draft.max} onChange={(e) => setDraft({ ...draft, max: Math.max(1, Math.min(20, Number(e.target.value) || 1)) })} />
        </label>
        <label className="flex items-center gap-1.5">
          <input type="radio" checked={draft.scope === "all"} onChange={() => setDraft({ ...draft, scope: "all" })} />
          {t("board.schedule.all")}
        </label>
        <label className="flex items-center gap-1.5">
          <input type="radio" checked={draft.scope === "picked"} onChange={() => setDraft({ ...draft, scope: "picked" })} />
          {t("board.schedule.picked", { n: picked })}
        </label>
        <Button
          size="sm"
          disabled={draft.days.length === 0}
          onClick={() =>
            void onSave(draft).then(() => {
              setSaved(true);
              setTimeout(() => setSaved(false), 2500);
            })
          }
        >
          {saved ? t("schedule.saved") : t("schedule.save")}
        </Button>
      </div>
      <p className="text-xs text-zinc-500">{t("board.schedule.hint")}</p>
      {board.schedule.lastRun && <p className="text-xs text-zinc-500">{t("board.schedule.last", { when: new Date(board.schedule.lastRun).toLocaleString(language, { dateStyle: "short", timeStyle: "short" }) })}</p>}
    </div>
  );
}

/**
 * The game's improvement board (Grow): Backlog, To do, In progress, Blocked
 * and Done. "Check now" has the AI fill the backlog; the creator writes
 * cards too, moves them to To do, and has the agent do one or all of them,
 * now or on a schedule. Nothing here publishes: finished cards wait for
 * Publish.
 */
export function BoardCard({ path }: { path: string }) {
  const { t, language } = useLanguage();
  const errorText = useErrorText();
  const runner = useRunner();
  const [board, setBoard] = useState<Board | null>(null);
  const [audience, setAudience] = useState("");
  const [form, setForm] = useState<{ edit?: BoardCardItem } | null>(null);
  const [open, setOpen] = useState<string | null>(null);
  const [showArchived, setShowArchived] = useState(false);
  const [showSchedule, setShowSchedule] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const mine = runner.path === path;
  const audienceText = (a: Audience) => [a.age === "any" ? "" : t(`audience.age.${a.age}`), a.note].filter(Boolean).join(" · ");

  const load = useCallback(async () => {
    try {
      // A card left "In progress" by a run the app no longer follows goes to Blocked.
      await boardRunner.releaseIfIdle(path, t("board.interrupted"));
      setBoard((await loadBoard(path)).board);
    } catch (reason) {
      setError(errorText(reason));
    }
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [path]);

  useEffect(() => {
    void load();
    core.projectSettings(path).then((s) => setAudience(s.audience ?? ""), () => undefined);
  }, [path, load]);

  // Follow the runner: reload when it moves on, and every few seconds while it works here (the agent adds cards).
  useEffect(() => {
    void load();
  }, [runner.current, runner.kind, load]);
  useEffect(() => {
    if (!mine) return;
    const timer = setInterval(() => void load(), 5000);
    return () => clearInterval(timer);
  }, [mine, load]);

  const change = async (fn: (b: Board) => Board) => {
    setError(null);
    try {
      setBoard(await changeBoard(path, fn));
    } catch (reason) {
      setError(reason instanceof BoardError ? t(`board.error.${reason.code}`) : errorText(reason));
    }
  };

  const context = { audience, language };
  const runCards = (ids: string[]) => void boardRunner.runCards(path, ids, context).then(() => load());
  const check = () => void boardRunner.runCheck(path, context).then(() => load());

  const undo = async (card: BoardCardItem) => {
    if (!card.done?.commit || !(await confirmed(t("board.undoConfirm", { title: card.title })))) return;
    try {
      await core.revertCommit(path, card.done.commit);
      await change((b) => undoneCard(b, card.id, t("board.undoneNote")));
    } catch (reason) {
      setError(errorText(reason));
    }
  };

  const remove = async (card: BoardCardItem) => {
    if (!(await confirmed(t("board.deleteConfirm", { title: card.title })))) return;
    await change((b) => removeCard(b, card.id));
  };

  const shown = (board ?? emptyBoard()).cards.filter((c) => showArchived || !c.archived);
  const todoRunnable = board ? runnable(board, "all") : [];
  const pending = board ? unpublished(board) : [];
  const archivedCount = board?.cards.filter((c) => c.archived).length ?? 0;
  const busyElsewhere = runner.kind !== null && !mine;

  const tile = (card: BoardCardItem) => {
    const expanded = open === card.id;
    const locked = Boolean(card.running);
    const isCurrent = mine && runner.current === card.id;
    return (
      <li key={card.id} className={clsx("space-y-2 rounded-lg border bg-white p-2.5 text-sm shadow-sm dark:bg-zinc-900", card.archived ? "opacity-60" : "", locked ? "border-sky-300 dark:border-sky-500/40" : "border-zinc-200 dark:border-zinc-800")}>
        <button type="button" className="focus-ring w-full text-left" onClick={() => setOpen(expanded ? null : card.id)}>
          <p className="flex items-start gap-1.5 font-medium text-zinc-900 dark:text-zinc-100">
            {locked && <Lock className="mt-0.5 h-3.5 w-3.5 shrink-0 text-sky-500" />}
            {card.next && <Star className="mt-0.5 h-3.5 w-3.5 shrink-0 fill-amber-400 text-amber-400" />}
            <span className="min-w-0">{card.title}</span>
          </p>
        </button>
        <div className="flex flex-wrap gap-1">
          <Badge>{t(`board.size.${card.size}`).split(" · ")[0]}</Badge>
          <Badge tone={SOURCE_TONE[card.source]}>{t(`board.source.${card.source}`)}</Badge>
          {card.human && (
            <Badge tone="amber" icon={User}>
              {t("board.human")}
            </Badge>
          )}
        </div>
        {card.why && <p className="text-xs text-zinc-500 dark:text-zinc-400">{card.why}</p>}
        {expanded && card.detail && <p className="whitespace-pre-wrap text-xs text-zinc-700 dark:text-zinc-300">{card.detail}</p>}
        {card.note && <p className="text-xs italic text-zinc-500">{card.note}</p>}
        {card.blocked && (
          <p className="rounded bg-amber-50 px-2 py-1 text-xs text-amber-900 dark:bg-amber-500/10 dark:text-amber-100">
            {card.blocked.code && (BLOCKED_CODES as readonly string[]).includes(card.blocked.code) && <span className="font-semibold">{t(`board.blocked.${card.blocked.code as BlockedCode}`)} </span>}
            {card.blocked.reason}
          </p>
        )}
        {card.done?.summary && expanded && <p className="whitespace-pre-wrap text-xs text-emerald-800 dark:text-emerald-200">{card.done.summary}</p>}
        {card.done?.shortId && <p className="font-mono text-[11px] text-zinc-500">{card.done.shortId}</p>}
        <div className="flex flex-wrap gap-1">
          {card.column === "backlog" && (
            <>
              <Button size="sm" variant="secondary" icon={ArrowRight} onClick={() => void change((b) => moveCard(b, card.id, "todo"))}>
                {t("board.column.todo")}
              </Button>
              <Button size="sm" variant="ghost" icon={Pencil} aria-label={t("board.edit")} title={t("board.edit")} onClick={() => setForm({ edit: card })} />
              <Button size="sm" variant="ghost" icon={Trash2} aria-label={t("board.delete")} title={t("board.delete")} onClick={() => void remove(card)} />
            </>
          )}
          {card.column === "todo" && (
            <>
              {card.human ? (
                <Button size="sm" variant="primary" icon={Check} onClick={() => void change((b) => markHumanDone(b, card.id))}>
                  {t("board.humanDone")}
                </Button>
              ) : (
                <Button size="sm" variant="primary" icon={Play} disabled={runner.kind !== null} onClick={() => runCards([card.id])}>
                  {t("board.run")}
                </Button>
              )}
              {!card.human && <Button size="sm" variant="ghost" icon={Star} aria-label={t("board.pickNext")} title={t("board.pickNext")} onClick={() => void change((b) => toggleNext(b, card.id))} />}
              <Button size="sm" variant="ghost" icon={ArrowUp} aria-label={t("board.up")} title={t("board.up")} onClick={() => void change((b) => reorderCard(b, card.id, -1))} />
              <Button size="sm" variant="ghost" icon={ArrowDown} aria-label={t("board.down")} title={t("board.down")} onClick={() => void change((b) => reorderCard(b, card.id, 1))} />
              <Button size="sm" variant="ghost" icon={ArrowLeft} aria-label={t("board.column.backlog")} title={t("board.column.backlog")} onClick={() => void change((b) => moveCard(b, card.id, "backlog"))} />
              <Button size="sm" variant="ghost" icon={Pencil} aria-label={t("board.edit")} title={t("board.edit")} onClick={() => setForm({ edit: card })} />
              <Button size="sm" variant="ghost" icon={Trash2} aria-label={t("board.delete")} title={t("board.delete")} onClick={() => void remove(card)} />
            </>
          )}
          {card.column === "doing" &&
            (isCurrent ? (
              <Button size="sm" variant="ghost" icon={Square} onClick={() => boardRunner.stop()}>
                {t("board.stop")}
              </Button>
            ) : (
              <span className="text-xs text-sky-700 dark:text-sky-300">{t("board.working")}</span>
            ))}
          {card.column === "blocked" && (
            <>
              <Button size="sm" variant="primary" icon={RotateCcw} disabled={runner.kind !== null || card.human} onClick={() => runCards([card.id])}>
                {t("board.retry")}
              </Button>
              <Button size="sm" variant="ghost" icon={ArrowLeft} onClick={() => void change((b) => moveCard(b, card.id, "todo"))}>
                {t("board.column.todo")}
              </Button>
              <Button size="sm" variant="ghost" icon={Trash2} aria-label={t("board.delete")} title={t("board.delete")} onClick={() => void remove(card)} />
            </>
          )}
          {card.column === "done" && (
            <>
              {card.done?.commit && !card.archived && (
                <Button size="sm" variant="ghost" icon={Undo2} onClick={() => void undo(card)}>
                  {t("board.undo")}
                </Button>
              )}
              <Button size="sm" variant="ghost" icon={card.archived ? ArchiveRestore : Archive} onClick={() => void change((b) => archiveCard(b, card.id, !card.archived))}>
                {t(card.archived ? "board.unarchive" : "board.archive")}
              </Button>
            </>
          )}
        </div>
      </li>
    );
  };

  return (
    <Card>
      <CardHeader
        title={t("board.title")}
        description={t("board.hint")}
        icon={KanbanSquare}
        action={
          <div className="flex flex-wrap gap-2">
            <Button icon={mine && runner.kind === "check" ? Loader2 : Search} disabled={runner.kind !== null} onClick={check}>
              {mine && runner.kind === "check" ? t("board.checking") : t("board.check")}
            </Button>
            <Button variant="primary" icon={Plus} onClick={() => setForm({})}>
              {t("board.new")}
            </Button>
          </div>
        }
      />
      <CardBody className="space-y-4">
        <p className="text-xs text-zinc-500 dark:text-zinc-400">
          {audience ? t("board.audience", { audience: audienceText(parseAudience(audience)) }) : t("board.noAudience")}{" "}
          <a className="text-indigo-600 underline dark:text-indigo-300" href={projectHref(path, "idea")}>
            {t("board.audienceEdit")}
          </a>
        </p>
        {mine && runner.kind === "cards" && (
          <div className="flex flex-wrap items-center gap-3 rounded-lg border border-sky-200 bg-sky-50 px-3 py-2 text-sm dark:border-sky-500/30 dark:bg-sky-500/10">
            <Loader2 className="h-4 w-4 animate-spin text-sky-600" />
            <span className="flex-1 text-sky-900 dark:text-sky-100">{t("board.running", { left: runner.queue.length })}</span>
            <Button size="sm" variant="ghost" icon={Square} onClick={() => boardRunner.stop()}>
              {t("board.stopAll")}
            </Button>
          </div>
        )}
        {busyElsewhere && <p className="text-sm text-zinc-500">{t("board.busyElsewhere")}</p>}
        {runner.stopped && !runner.kind && <p className="rounded-lg bg-amber-50 px-3 py-2 text-sm text-amber-900 dark:bg-amber-500/10 dark:text-amber-100">{errorText({ code: runner.stopped.code, message: runner.stopped.message })}</p>}
        {pending.length > 0 && (
          <div className="flex flex-wrap items-center gap-3 rounded-lg border border-emerald-200 bg-emerald-50 px-3 py-2 text-sm dark:border-emerald-500/30 dark:bg-emerald-500/10">
            <span className="flex-1 text-emerald-900 dark:text-emerald-100">{t("board.unpublished", { n: pending.length })}</span>
            <LinkButton size="sm" href={projectHref(path, "publish")}>
              {t("journey.publish.title")}
            </LinkButton>
          </div>
        )}
        {form && (
          <CardForm
            path={path}
            audience={audience}
            start={form.edit}
            allowColumn={!form.edit}
            onCancel={() => setForm(null)}
            onSave={async (fields, column) => {
              await change((b) => (form.edit ? editCard(b, form.edit.id, fields) : addCard(b, fields, column)));
              // A new card's form stays open, empty, for the next one; an edit is done.
              if (form.edit) setForm(null);
            }}
          />
        )}
        {error && <p className="text-sm text-red-600 dark:text-red-400">{error}</p>}
        <div className="board-scroll -mx-1 overflow-x-auto pb-2">
          <div className="grid min-w-[1050px] grid-cols-5 gap-3 px-1">
            {COLUMNS.map((column) => {
              const cards = shown.filter((c) => c.column === column);
              return (
                <section key={column} className={clsx("flex max-h-[34rem] min-h-40 flex-col gap-2 rounded-xl border-2 border-dashed bg-zinc-50/60 p-2 dark:bg-zinc-900/40", COLUMN_TONE[column])}>
                  <header className="flex items-center justify-between gap-2 px-1">
                    <h4 className="text-xs font-semibold uppercase tracking-wide text-zinc-600 dark:text-zinc-300">
                      {t(`board.column.${column}`)} <span className="text-zinc-400">{cards.length}</span>
                    </h4>
                    {column === "todo" && todoRunnable.length > 0 && (
                      <Button size="sm" variant="primary" icon={Play} disabled={runner.kind !== null} onClick={() => runCards(todoRunnable.map((c) => c.id))}>
                        {t("board.runAll")}
                      </Button>
                    )}
                  </header>
                  {board === null ? null : cards.length === 0 ? (
                    <p className="px-1 text-xs text-zinc-400">{t(`board.empty.${column}`)}</p>
                  ) : (
                    <ul className="board-scroll -mr-1 min-h-0 flex-1 space-y-2 overflow-y-auto pr-1">{cards.map(tile)}</ul>
                  )}
                </section>
              );
            })}
          </div>
        </div>
        <div className="flex flex-wrap items-center gap-2">
          <Button size="sm" variant="ghost" icon={CalendarClock} onClick={() => setShowSchedule(!showSchedule)}>
            {t("board.schedule.title")}
            {board?.schedule.enabled ? ` · ${t("board.schedule.on")}` : ""}
          </Button>
          {archivedCount > 0 && (
            <Button size="sm" variant="ghost" icon={Archive} onClick={() => setShowArchived(!showArchived)}>
              {t(showArchived ? "board.hideArchived" : "board.showArchived", { n: archivedCount })}
            </Button>
          )}
        </div>
        {showSchedule && board && <ScheduleEditor board={board} onSave={(schedule) => change((b) => ({ ...b, schedule }))} />}
      </CardBody>
    </Card>
  );
}
