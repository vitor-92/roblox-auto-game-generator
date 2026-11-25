// The improvement board of a game (Grow): cards in five columns, kept in
// `board.json` in the game's folder (with the app's other notes on the game:
// local runs and routines, launch progress) (left out of git, so undoing a card's
// commit never fights with the board). The agent appends cards to it during
// a check or when it splits a card; everything else here is pure, so the
// screen, the runner and the scheduler share the same rules.

export const BOARD_FILE = "board.json";

export const COLUMNS = ["backlog", "todo", "doing", "blocked", "done"] as const;
export type Column = (typeof COLUMNS)[number];
export type CardSize = "S" | "M" | "L";
/** Where a card came from: the AI's check (code, numbers, playing it as a player), the creator, or the build roadmap. */
export type CardSource = "ai_code" | "ai_numbers" | "ai_player" | "you" | "roadmap";
const SOURCES: CardSource[] = ["ai_code", "ai_numbers", "ai_player", "you", "roadmap"];

export type Card = {
  id: string;
  title: string;
  detail: string;
  why: string;
  size: CardSize;
  source: CardSource;
  column: Column;
  /** Work only the creator can do (Creator Hub, images...): steps in `detail`, never sent to the agent. */
  human: boolean;
  /** Picked for the next scheduled run. */
  next?: boolean;
  /** The card this one was split from. */
  parent?: string;
  createdAt: string;
  /** The agent is working on it: nobody else may move or change it. */
  running?: { since: string; runId?: string };
  blocked?: { reason: string; code?: string; at: string };
  done?: { at: string; commit?: string; shortId?: string; summary?: string };
  archived?: boolean;
  /** A short note from the app (an undone change, an interrupted run). */
  note?: string;
};

export type BoardSchedule = {
  enabled: boolean;
  hour: number;
  minute: number;
  /** Days of the week it runs on (0 = Sunday). */
  days: number[];
  /** The most cards one scheduled run does. */
  max: number;
  /** Every card in To do, or only the ones picked for the next run. */
  scope: "all" | "picked";
  lastRun?: string;
};

/** One cycle of a local autonomous run (the same shape the server's runs have). */
export type LocalCycle = { seq: number; sessionId: string | null; outcome: string | null; summary: string; commit: { id: string; shortId: string; summary: string } | null };
/** Cycles in a row run on this computer, on the creator's own AI plan. */
export type LocalAutonomy = { id: string; maxCycles: number; status: "running" | "done" | "stopped"; stopReason: string | null; createdAt: string; cycles: LocalCycle[] };
/** The nightly cycle or the weekly analysis, run on this computer on the creator's own AI plan. */
export type Routine = { kind: "cycle" | "analysis"; enabled: boolean; hour: number; minute: number; days: number[]; lastRun?: string };

export type Board = {
  version: 1;
  cards: Card[];
  /** Titles of AI suggestions the creator deleted, so a check does not suggest them again. */
  dismissed: string[];
  schedule: BoardSchedule;
  /** When the game was last published live, to tell finished cards players do not have yet. */
  lastLivePublish?: string;
  /** Local autonomous runs, newest last (at most 20 kept). */
  autonomy?: LocalAutonomy[];
  /** Local nightly cycle and weekly analysis. */
  routines?: Routine[];
  /** What was done for the game's launch (Launch step), kept with the game so every copy of the app sees it. */
  launch?: { imagesSent: boolean; productsDone: boolean; pasted: string[]; questionnaireSent?: boolean; passesDone?: boolean; idsToWire?: boolean; pageText?: string };
};

export const MAX_LOCAL_RUNS = 20;

export const MAX_CARDS = 300;
export const MAX_DISMISSED = 300;
export const DEFAULT_SCHEDULE: BoardSchedule = { enabled: false, hour: 2, minute: 0, days: [0, 1, 2, 3, 4, 5, 6], max: 3, scope: "all" };

export function emptyBoard(): Board {
  return { version: 1, cards: [], dismissed: [], schedule: { ...DEFAULT_SCHEDULE } };
}

const str = (value: unknown, max: number) => (typeof value === "string" ? value.trim().slice(0, max) : "");
const iso = (value: unknown) => (typeof value === "string" && !Number.isNaN(Date.parse(value)) ? value : undefined);
const slug = (text: string) =>
  text
    .toLowerCase()
    .normalize("NFD")
    .replace(/[̀-ͯ]/g, "")
    .replace(/[^a-z0-9]+/g, "-")
    .replace(/^-|-$/g, "")
    .slice(0, 40) || "card";

function readSchedule(raw: unknown): BoardSchedule {
  const v = (raw && typeof raw === "object" ? raw : {}) as Record<string, unknown>;
  const int = (x: unknown, min: number, max: number, fallback: number) => (typeof x === "number" && Number.isInteger(x) && x >= min && x <= max ? x : fallback);
  const days = Array.isArray(v.days) ? [...new Set(v.days.filter((d): d is number => typeof d === "number" && Number.isInteger(d) && d >= 0 && d <= 6))].sort() : DEFAULT_SCHEDULE.days;
  return {
    enabled: v.enabled === true,
    hour: int(v.hour, 0, 23, DEFAULT_SCHEDULE.hour),
    minute: int(v.minute, 0, 59, DEFAULT_SCHEDULE.minute),
    days,
    max: int(v.max, 1, 20, DEFAULT_SCHEDULE.max),
    scope: v.scope === "picked" ? "picked" : "all",
    lastRun: iso(v.lastRun),
  };
}

function readCard(raw: unknown, now: string): Card | null {
  if (!raw || typeof raw !== "object") return null;
  const v = raw as Record<string, unknown>;
  const title = str(v.title, 160);
  if (!title) return null;
  const column = (COLUMNS as readonly unknown[]).includes(v.column) ? (v.column as Column) : "backlog";
  const card: Card = {
    id: str(v.id, 80).replace(/[^\w-]/g, "") || slug(title),
    title,
    detail: str(v.detail, 3000),
    why: str(v.why, 600),
    size: v.size === "S" || v.size === "L" ? v.size : "M",
    source: SOURCES.includes(v.source as CardSource) ? (v.source as CardSource) : "ai_code",
    column,
    human: v.human === true,
    createdAt: iso(v.createdAt) ?? now,
  };
  if (v.next === true) card.next = true;
  const parent = str(v.parent, 80);
  if (parent) card.parent = parent;
  const r = v.running as Record<string, unknown> | undefined;
  if (r && typeof r === "object" && iso(r.since)) card.running = { since: r.since as string, ...(str(r.runId, 64) ? { runId: str(r.runId, 64) } : {}) };
  const b = v.blocked as Record<string, unknown> | undefined;
  if (b && typeof b === "object") card.blocked = { reason: str(b.reason, 600), at: iso(b.at) ?? now, ...(str(b.code, 40) ? { code: str(b.code, 40) } : {}) };
  const d = v.done as Record<string, unknown> | undefined;
  if (d && typeof d === "object") {
    card.done = { at: iso(d.at) ?? now };
    for (const key of ["commit", "shortId", "summary"] as const) {
      const value = str(d[key], key === "summary" ? 1200 : 64);
      if (value) card.done[key] = value;
    }
  }
  if (v.archived === true) card.archived = true;
  const note = str(v.note, 300);
  if (note) card.note = note;
  return card;
}

function readAutonomy(raw: unknown): LocalAutonomy | null {
  if (!raw || typeof raw !== "object") return null;
  const v = raw as Record<string, unknown>;
  const id = str(v.id, 64);
  const createdAt = iso(v.createdAt);
  if (!id || !createdAt) return null;
  const cycles = (Array.isArray(v.cycles) ? v.cycles : []).flatMap((c): LocalCycle[] => {
    if (!c || typeof c !== "object") return [];
    const x = c as Record<string, unknown>;
    const commit = x.commit && typeof x.commit === "object" ? (x.commit as Record<string, unknown>) : null;
    return [
      {
        seq: typeof x.seq === "number" ? x.seq : 0,
        sessionId: str(x.sessionId, 64) || null,
        outcome: str(x.outcome, 40) || null,
        summary: str(x.summary, 1200),
        commit: commit && str(commit.id, 64) ? { id: str(commit.id, 64), shortId: str(commit.shortId, 16), summary: str(commit.summary, 200) } : null,
      },
    ];
  });
  const status = v.status === "running" || v.status === "done" ? v.status : "stopped";
  return { id, maxCycles: typeof v.maxCycles === "number" ? Math.max(1, Math.min(10, Math.round(v.maxCycles))) : 1, status, stopReason: str(v.stopReason, 40) || null, createdAt, cycles };
}

function readRoutine(raw: unknown): Routine | null {
  if (!raw || typeof raw !== "object") return null;
  const v = raw as Record<string, unknown>;
  if (v.kind !== "cycle" && v.kind !== "analysis") return null;
  const timing = readSchedule(v);
  return { kind: v.kind, enabled: timing.enabled, hour: timing.hour, minute: timing.minute, days: timing.days, ...(timing.lastRun ? { lastRun: timing.lastRun } : {}) };
}

/** A local routine as a schedule, to share `scheduleDue`. */
export function routineSchedule(routine: Routine): BoardSchedule {
  return { enabled: routine.enabled, hour: routine.hour, minute: routine.minute, days: routine.days, max: 1, scope: "all", ...(routine.lastRun ? { lastRun: routine.lastRun } : {}) };
}

/** Replaces (or adds) the local routine of that kind. */
export function withRoutine(board: Board, routine: Routine): Board {
  const others = (board.routines ?? []).filter((r) => r.kind !== routine.kind);
  return { ...board, routines: [...others, routine] };
}

/** Adds or updates a local autonomous run, keeping the newest 20. */
export function withAutonomy(board: Board, run: LocalAutonomy): Board {
  const others = (board.autonomy ?? []).filter((r) => r.id !== run.id);
  return { ...board, autonomy: [...others, run].slice(-MAX_LOCAL_RUNS) };
}

/** The tasks of a local autonomous cycle and of the local routines (what the server sends for its own). */
export function autonomousTask(seq: number, max: number, language = "en"): string {
  return `Autonomous cycle ${seq} of ${max}: choose the most important task yourself and do it. Keep the change small enough to finish and check in this cycle.
Write the final reply in ${LANGUAGE[language] ?? "English"}.`;
}
/** A local routine's request, with the language of the reply. */
export function routineTask(kind: Routine["kind"], language = "en"): string {
  return `${ROUTINE_TASKS[kind]}
Write the final reply in ${LANGUAGE[language] ?? "English"}.`;
}
export const ROUTINE_TASKS: Record<Routine["kind"], string> = {
  cycle: "Scheduled nightly cycle: choose the most important task yourself and do it.",
  analysis: "Scheduled weekly analysis.",
};

/** The file as the app, the agent or the creator left it; lenient with anything odd. Never null: a broken file is an empty board. */
export function parseBoard(raw: string | null, now = new Date().toISOString()): Board {
  if (!raw) return emptyBoard();
  let data: unknown;
  try {
    data = JSON.parse(raw.replace(/^﻿/, ""));
  } catch {
    return emptyBoard();
  }
  if (!data || typeof data !== "object") return emptyBoard();
  const v = data as Record<string, unknown>;
  const seen = new Set<string>();
  const cards: Card[] = [];
  for (const entry of Array.isArray(v.cards) ? v.cards.slice(0, MAX_CARDS) : []) {
    const card = readCard(entry, now);
    if (!card) continue;
    let id = card.id;
    for (let n = 2; seen.has(id); n++) id = `${card.id}-${n}`;
    seen.add(id);
    cards.push({ ...card, id });
  }
  const dismissed = Array.isArray(v.dismissed) ? v.dismissed.filter((d): d is string => typeof d === "string").map((d) => d.slice(0, 160)).slice(-MAX_DISMISSED) : [];
  const board: Board = { version: 1, cards, dismissed, schedule: readSchedule(v.schedule) };
  const published = iso(v.lastLivePublish);
  if (published) board.lastLivePublish = published;
  const autonomy = Array.isArray(v.autonomy) ? v.autonomy.map(readAutonomy).filter((a): a is LocalAutonomy => a !== null).slice(-MAX_LOCAL_RUNS) : [];
  if (autonomy.length) board.autonomy = autonomy;
  const routines = Array.isArray(v.routines) ? v.routines.map(readRoutine).filter((r): r is Routine => r !== null) : [];
  if (routines.length) board.routines = routines;
  if (v.launch && typeof v.launch === "object") {
    const l = v.launch as Record<string, unknown>;
    const pasted = Array.isArray(l.pasted) ? l.pasted.filter((p): p is string => typeof p === "string").map((p) => p.slice(0, 80)).slice(0, 50) : [];
    board.launch = { imagesSent: l.imagesSent === true, productsDone: l.productsDone === true, pasted };
    // Later marks: kept only when there, so older boards read the same.
    for (const key of ["questionnaireSent", "passesDone", "idsToWire"] as const) if (typeof l[key] === "boolean") board.launch[key] = l[key];
    if (typeof l.pageText === "string") board.launch.pageText = l.pageText;
  }
  return board;
}

export function serializeBoard(board: Board): string {
  return `${JSON.stringify(board, null, 2)}\n`;
}

/** A refusal the screen turns into text: the card is being worked on, or the move is not allowed. */
export class BoardError extends Error {
  constructor(readonly code: "locked" | "not_found" | "not_allowed") {
    super(code);
  }
}

function find(board: Board, id: string): Card {
  const card = board.cards.find((c) => c.id === id);
  if (!card) throw new BoardError("not_found");
  return card;
}

function unlocked(board: Board, id: string): Card {
  const card = find(board, id);
  if (card.running) throw new BoardError("locked");
  return card;
}

const replace = (board: Board, card: Card): Board => ({ ...board, cards: board.cards.map((c) => (c.id === card.id ? card : c)) });

/** A card the creator writes (Backlog or To do). */
export function addCard(board: Board, fields: { title: string; detail?: string; why?: string; size?: CardSize; human?: boolean }, column: "backlog" | "todo", now = new Date()): Board {
  const title = fields.title.trim().slice(0, 160);
  if (!title) throw new BoardError("not_allowed");
  const base = `you-${slug(title)}`;
  let id = base;
  for (let n = 2; board.cards.some((c) => c.id === id); n++) id = `${base}-${n}`;
  const card: Card = {
    id,
    title,
    detail: (fields.detail ?? "").trim().slice(0, 3000),
    why: (fields.why ?? "").trim().slice(0, 600),
    size: fields.size ?? "M",
    source: "you",
    column,
    human: fields.human === true,
    createdAt: now.toISOString(),
  };
  return { ...board, cards: [...board.cards, card] };
}

/** Edits a card's text; not while the agent works on it, and never a finished one. */
export function editCard(board: Board, id: string, fields: Partial<Pick<Card, "title" | "detail" | "why" | "size" | "human">>): Board {
  const card = unlocked(board, id);
  if (card.column === "done") throw new BoardError("not_allowed");
  const next = { ...card, ...fields };
  next.title = next.title.trim().slice(0, 160) || card.title;
  return replace(board, next);
}

/**
 * Moves a card to another column (at its end). The creator may move cards
 * freely, except one the agent is working on; "doing" is the agent's.
 */
export function moveCard(board: Board, id: string, column: Column): Board {
  const card = unlocked(board, id);
  if (column === "doing" || card.column === column) throw new BoardError("not_allowed");
  const moved: Card = { ...card, column };
  if (column !== "blocked") delete moved.blocked;
  if (column !== "done") delete moved.done;
  if (column !== "todo") delete moved.next;
  delete moved.archived;
  return { ...board, cards: [...board.cards.filter((c) => c.id !== id), moved] };
}

/** Deletes a card from Backlog, To do or Blocked; a deleted AI suggestion is remembered so it is not suggested again. Finished cards are archived instead. */
export function removeCard(board: Board, id: string): Board {
  const card = unlocked(board, id);
  if (card.column === "done" || card.column === "doing") throw new BoardError("not_allowed");
  const dismissed = card.source.startsWith("ai_") ? [...board.dismissed, card.title].slice(-MAX_DISMISSED) : board.dismissed;
  return { ...board, cards: board.cards.filter((c) => c.id !== id), dismissed };
}

export function archiveCard(board: Board, id: string, archived = true): Board {
  const card = find(board, id);
  if (card.column !== "done") throw new BoardError("not_allowed");
  const next = { ...card };
  if (archived) next.archived = true;
  else delete next.archived;
  return replace(board, next);
}

/** Moves a card one place up (-1) or down (+1) among the cards of its column. */
export function reorderCard(board: Board, id: string, direction: -1 | 1): Board {
  const card = find(board, id);
  const same = board.cards.map((c, i) => ({ c, i })).filter(({ c }) => c.column === card.column && !c.archived);
  const at = same.findIndex(({ c }) => c.id === id);
  const other = same[at + direction];
  if (!other) return board;
  const cards = [...board.cards];
  cards[same[at].i] = other.c;
  cards[other.i] = card;
  return { ...board, cards };
}

/** Picks (or unpicks) a To do card for the next scheduled run. */
export function toggleNext(board: Board, id: string): Board {
  const card = unlocked(board, id);
  if (card.column !== "todo" || card.human) throw new BoardError("not_allowed");
  const next = { ...card };
  if (card.next) delete next.next;
  else next.next = true;
  return replace(board, next);
}

/** The creator did a card only they can do ("I did it"). */
export function markHumanDone(board: Board, id: string, now = new Date()): Board {
  const card = unlocked(board, id);
  if (!card.human) throw new BoardError("not_allowed");
  return replace(board, { ...card, column: "done", done: { at: now.toISOString() } });
}

/** Cards the agent can do now, in board order: To do (all, the picked ones, or the ids given). */
export function runnable(board: Board, scope: "all" | "picked" | string[]): Card[] {
  return board.cards.filter((c) => {
    if (c.human || c.running || c.archived) return false;
    if (Array.isArray(scope)) return scope.includes(c.id) && (c.column === "todo" || c.column === "blocked");
    return c.column === "todo" && (scope === "all" || c.next === true);
  });
}

/** The agent starts on a card: it goes to In progress and is locked. */
export function startCard(board: Board, id: string, now = new Date()): Board {
  const card = unlocked(board, id);
  const next: Card = { ...card, column: "doing", running: { since: now.toISOString() } };
  delete next.blocked;
  delete next.next;
  delete next.note;
  return { ...board, cards: board.cards.map((c) => (c.id === id ? next : c)) };
}

export function setRunId(board: Board, id: string, runId: string): Board {
  const card = find(board, id);
  if (!card.running) return board;
  return replace(board, { ...card, running: { ...card.running, runId } });
}

export type CardOutcome =
  | { kind: "done"; commit?: string; shortId?: string; summary: string }
  | { kind: "blocked"; reason: string; code?: string }
  | { kind: "back"; note?: string };

/** The run ended: Done, Blocked (with why), or back to To do (stopped by the creator). The lock is released. */
export function finishCard(board: Board, id: string, outcome: CardOutcome, now = new Date()): Board {
  const card = find(board, id);
  const next: Card = { ...card };
  delete next.running;
  const at = now.toISOString();
  if (outcome.kind === "done") {
    next.column = "done";
    next.done = { at, summary: outcome.summary.slice(0, 1200), ...(outcome.commit ? { commit: outcome.commit } : {}), ...(outcome.shortId ? { shortId: outcome.shortId } : {}) };
    delete next.blocked;
  } else if (outcome.kind === "blocked") {
    next.column = "blocked";
    next.blocked = { reason: outcome.reason.slice(0, 600), at, ...(outcome.code ? { code: outcome.code } : {}) };
  } else {
    next.column = "todo";
    if (outcome.note) next.note = outcome.note;
  }
  return replace(board, next);
}

/** Cards left locked by a run that is no longer followed (the app closed mid-run): they go to Blocked so the creator decides. */
export function releaseStale(board: Board, reason: string, now = new Date()): Board {
  return board.cards.filter((c) => c.running).reduce((b, c) => finishCard(b, c.id, { kind: "blocked", reason, code: "interrupted" }, now), board);
}

/** A finished card undone in the history: back to To do with a note. */
export function undoneCard(board: Board, id: string, note: string): Board {
  const card = find(board, id);
  const next: Card = { ...card, column: "todo", note };
  delete next.done;
  delete next.archived;
  return replace(board, next);
}

/** Finished cards players do not have yet: done after the last live publish. */
export function unpublished(board: Board): Card[] {
  const since = board.lastLivePublish ? Date.parse(board.lastLivePublish) : 0;
  return board.cards.filter((c) => c.column === "done" && !c.human && c.done && Date.parse(c.done.at) > since);
}

/** Whether the schedule is due at `now` (local time): a chosen day, at or after its time, not later than two hours, once a day. */
export function scheduleDue(schedule: BoardSchedule, now: Date): boolean {
  if (!schedule.enabled || !schedule.days.includes(now.getDay())) return false;
  const at = new Date(now);
  at.setHours(schedule.hour, schedule.minute, 0, 0);
  const late = now.getTime() - at.getTime();
  if (late < 0 || late > 2 * 60 * 60 * 1000) return false;
  if (!schedule.lastRun) return true;
  const last = new Date(schedule.lastRun);
  return !(last.getFullYear() === now.getFullYear() && last.getMonth() === now.getMonth() && last.getDate() === now.getDate());
}

/** The cards a scheduled run does: To do (all or the picked ones), at most `max`. */
export function scheduledCards(board: Board): Card[] {
  return runnable(board, board.schedule.scope).slice(0, board.schedule.max);
}

const LANGUAGE: Record<string, string> = { en: "English", es: "Spanish", pt: "Brazilian Portuguese", zh: "Simplified Chinese" };
export type RunContext = { audience: string; language: string };

/** The request for a card's run. Its first line names the card (it becomes the commit message). */
export function cardTask(card: Card, context: RunContext): string {
  return [
    `Board card: ${card.title}`,
    `Card id: ${card.id}`,
    card.detail ? `Detail: ${card.detail}` : "",
    card.why ? `Why: ${card.why}` : "",
    `Size: ${card.size}`,
    card.note ? `Note from the last try: ${card.note}` : "",
    context.audience ? `Players the game is for: ${context.audience}` : "",
    `Write the final reply and any new card in ${LANGUAGE[context.language] ?? "English"}.`,
  ]
    .filter(Boolean)
    .join("\n");
}

/** The request for a check: the players, the language, and how full the board is. */
export function checkTask(board: Board, context: RunContext): string {
  const open = board.cards.filter((c) => c.column !== "done").length;
  return [
    "Board check: look for improvements and add them to the backlog.",
    context.audience ? `Players the game is for: ${context.audience}` : "Players the game is for: not set; judge for a typical Roblox player.",
    `The board has ${board.cards.length} cards (${open} not done) and ${board.dismissed.length} dismissed suggestions.`,
    `Write the cards and the final reply in ${LANGUAGE[context.language] ?? "English"}.`,
  ].join("\n");
}

/** Why a run did not finish a card, from its progress and the checks after it. */
export function outcomeOf(
  run: { status: string; stopCode?: string | null; finalText: string },
  failedChecks: string[],
  stoppedByCreator: boolean,
): CardOutcome {
  const text = run.finalText.trim();
  if (run.status === "done") {
    if (failedChecks.length) return { kind: "blocked", reason: failedChecks.join(", "), code: "checks_failed" };
    const blocked = /^BLOCKED:\s*(.+)$/im.exec(text);
    if (blocked) return { kind: "blocked", reason: blocked[1].trim(), code: "needs_you" };
    return { kind: "done", summary: text };
  }
  if (stoppedByCreator) return { kind: "back" };
  if (run.stopCode) return { kind: "blocked", reason: text, code: run.stopCode };
  return { kind: "blocked", reason: text, code: "failed" };
}

/** Stops that mean no more cards can run now (the plan's or the credits' limit). */
export const LIMIT_CODES = new Set(["no_credits", "daily_limit", "monthly_limit", "claude_limit", "codex_limit"]);
