import { CalendarClock } from "lucide-react";
import { useCallback, useEffect, useState } from "react";
import { core, type AiAccount, type ScheduleKind, type ScheduleRow } from "../core";
import { withRoutine, type Routine } from "../board";
import { changeBoard, loadBoard } from "../boardRunner";
import { useErrorText, useLanguage } from "../language";
import { Badge, Button, Card, CardBody, CardHeader } from "../ui";

const pad = (n: number) => String(n).padStart(2, "0");
const DEFAULTS: Record<ScheduleKind, { hour: number; minute: number; weekday: number | null }> = {
  cycle: { hour: 2, minute: 0, weekday: null },
  analysis: { hour: 9, minute: 0, weekday: 1 },
};

/** The creator's time zone, as the server needs it (IANA name). */
export function localTimezone(): string {
  return Intl.DateTimeFormat().resolvedOptions().timeZone || "UTC";
}

function ScheduleRowEditor({ path, kind, saved, onSaved }: { path: string; kind: ScheduleKind; saved: ScheduleRow | undefined; onSaved: () => void }) {
  const { t, language } = useLanguage();
  const errorText = useErrorText();
  const start = saved ?? { ...DEFAULTS[kind], enabled: false };
  const [enabled, setEnabled] = useState(start.enabled);
  const [time, setTime] = useState(`${pad(start.hour)}:${pad(start.minute)}`);
  const [weekday, setWeekday] = useState(start.weekday ?? 1);
  const [busy, setBusy] = useState(false);
  const [message, setMessage] = useState<{ ok: boolean; text: string } | null>(null);

  const save = async () => {
    const [hour, minute] = time.split(":").map(Number);
    setBusy(true);
    setMessage(null);
    try {
      await core.saveSchedule(path, { kind, hour, minute, weekday: kind === "analysis" ? weekday : null, timezone: localTimezone(), enabled });
      setMessage({ ok: true, text: t("schedule.saved") });
      onSaved();
    } catch (reason) {
      setMessage({ ok: false, text: errorText(reason) });
    } finally {
      setBusy(false);
    }
  };

  const days = Array.from({ length: 7 }, (_, d) => new Intl.DateTimeFormat(language, { weekday: "long" }).format(new Date(Date.UTC(2026, 10, 15 + d, 12))));
  const last = saved?.lastRun;
  const when = last ? new Date(last.at).toLocaleString(language, { dateStyle: "short", timeStyle: "short" }) : "";

  return (
    <div className="space-y-2 rounded-lg border border-zinc-100 p-3 dark:border-zinc-800">
      <div className="flex flex-wrap items-center gap-3">
        <label className="flex items-center gap-2 text-sm font-medium text-zinc-800 dark:text-zinc-200">
          <input type="checkbox" checked={enabled} onChange={(e) => setEnabled(e.target.checked)} />
          {t(`schedule.${kind}`)}
        </label>
        {kind === "analysis" && (
          <select className="input py-1" value={weekday} onChange={(e) => setWeekday(Number(e.target.value))} aria-label={t("schedule.weekday")}>
            {days.map((name, d) => (
              <option key={d} value={d}>
                {name}
              </option>
            ))}
          </select>
        )}
        <input className="input w-36 py-1" type="time" value={time} onChange={(e) => setTime(e.target.value)} aria-label={t("schedule.time")} />
        <Button size="sm" onClick={() => void save()} disabled={busy || !/^\d{2}:\d{2}$/.test(time)}>
          {t("schedule.save")}
        </Button>
      </div>
      <p className="text-xs text-zinc-500">{t(`schedule.${kind}Hint`)}</p>
      {last && (
        <p className="flex items-center gap-2 text-xs">
          <Badge tone={last.status === "started" ? "green" : "amber"}>{t(`schedule.last.${last.status}`)}</Badge>
          <span className="text-zinc-600 dark:text-zinc-400">
            {when}
            {last.status === "refused" && last.code ? ` · ${errorText({ code: last.code, message: last.code })}` : ""}
          </span>
        </p>
      )}
      {message && <p className={message.ok ? "text-xs text-emerald-700 dark:text-emerald-300" : "text-xs text-red-600 dark:text-red-400"}>{message.text}</p>}
    </div>
  );
}

/**
 * The same editor on the creator's own AI plan: the routine is kept in the
 * game's board and run by this computer (boardScheduler); the server's
 * schedule of that kind is turned off so it never runs on credits.
 */
function LocalRoutineEditor({ path, kind, saved, server, onSaved }: { path: string; kind: ScheduleKind; saved: Routine | undefined; server: ScheduleRow | undefined; onSaved: () => void }) {
  const { t, language } = useLanguage();
  const errorText = useErrorText();
  const start = saved ?? { kind, enabled: false, hour: DEFAULTS[kind].hour, minute: DEFAULTS[kind].minute, days: kind === "analysis" ? [DEFAULTS.analysis.weekday ?? 1] : [0, 1, 2, 3, 4, 5, 6] };
  const [enabled, setEnabled] = useState(start.enabled);
  const [time, setTime] = useState(`${pad(start.hour)}:${pad(start.minute)}`);
  const [weekday, setWeekday] = useState(start.days[0] ?? 1);
  const [message, setMessage] = useState<{ ok: boolean; text: string } | null>(null);

  const save = async () => {
    const [hour, minute] = time.split(":").map(Number);
    try {
      const routine: Routine = { kind, enabled, hour, minute, days: kind === "analysis" ? [weekday] : [0, 1, 2, 3, 4, 5, 6], ...(saved?.lastRun ? { lastRun: saved.lastRun } : {}) };
      await changeBoard(path, (b) => withRoutine(b, routine));
      // Never both: the server's schedule of this kind would run on credits.
      if (server?.enabled) await core.saveSchedule(path, { kind, hour: server.hour, minute: server.minute, weekday: server.weekday, timezone: server.timezone, enabled: false });
      setMessage({ ok: true, text: t("schedule.saved") });
      onSaved();
    } catch (reason) {
      setMessage({ ok: false, text: errorText(reason) });
    }
  };

  const days = Array.from({ length: 7 }, (_, d) => new Intl.DateTimeFormat(language, { weekday: "long" }).format(new Date(Date.UTC(2026, 10, 15 + d, 12))));
  return (
    <div className="space-y-2 rounded-lg border border-zinc-100 p-3 dark:border-zinc-800">
      <div className="flex flex-wrap items-center gap-3">
        <label className="flex items-center gap-2 text-sm font-medium text-zinc-800 dark:text-zinc-200">
          <input type="checkbox" checked={enabled} onChange={(e) => setEnabled(e.target.checked)} />
          {t(`schedule.${kind}`)}
        </label>
        {kind === "analysis" && (
          <select className="input py-1" value={weekday} onChange={(e) => setWeekday(Number(e.target.value))} aria-label={t("schedule.weekday")}>
            {days.map((name, d) => (
              <option key={d} value={d}>
                {name}
              </option>
            ))}
          </select>
        )}
        <input className="input w-36 py-1" type="time" value={time} onChange={(e) => setTime(e.target.value)} aria-label={t("schedule.time")} />
        <Button size="sm" onClick={() => void save()} disabled={!/^\d{2}:\d{2}$/.test(time)}>
          {t("schedule.save")}
        </Button>
      </div>
      <p className="text-xs text-zinc-500">{t(`schedule.${kind}Hint`)}</p>
      {saved?.lastRun && <p className="text-xs text-zinc-500">{t("board.schedule.last", { when: new Date(saved.lastRun).toLocaleString(language, { dateStyle: "short", timeStyle: "short" }) })}</p>}
      {message && <p className={message.ok ? "text-xs text-emerald-700 dark:text-emerald-300" : "text-xs text-red-600 dark:text-red-400"}>{message.text}</p>}
    </div>
  );
}

/** Nightly cycle and weekly analysis for this game, run by the server while the app is open (even in the tray), or by this computer on the creator's own AI plan. */
export function SchedulesCard({ path }: { path: string }) {
  const { t } = useLanguage();
  const errorText = useErrorText();
  const [rows, setRows] = useState<ScheduleRow[] | null>(null);
  const [routines, setRoutines] = useState<Routine[]>([]);
  const [account, setAccount] = useState<AiAccount | null>(null);
  const [error, setError] = useState<string | null>(null);
  const local = account === "claude" || account === "codex";

  useEffect(() => {
    core.aiAccount().then(setAccount, () => setAccount("credits"));
  }, []);

  const load = useCallback(async () => {
    try {
      const [id, list, board] = await Promise.all([core.projectId(path), core.schedules().catch(() => ({ schedules: [] as ScheduleRow[] })), loadBoard(path)]);
      setRows(list.schedules.filter((s) => s.projectId === id));
      setRoutines(board.board.routines ?? []);
      setError(null);
    } catch (reason) {
      setError(errorText(reason));
    }
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [path]);

  useEffect(() => {
    void load();
  }, [load]);

  return (
    <Card>
      <CardHeader title={t("schedule.title")} description={t("schedule.hint")} icon={CalendarClock} />
      <CardBody className="space-y-3">
        {error && <p className="text-sm text-red-600 dark:text-red-400">{error}</p>}
        {local && <p className="text-xs text-zinc-500">{t("schedule.local")}</p>}
        {rows &&
          account !== null &&
          (["cycle", "analysis"] as const).map((kind) =>
            local ? (
              <LocalRoutineEditor
                key={`local-${kind}-${routines.find((r) => r.kind === kind)?.lastRun ?? "new"}`}
                path={path}
                kind={kind}
                saved={routines.find((r) => r.kind === kind)}
                server={rows.find((r) => r.kind === kind)}
                onSaved={() => void load()}
              />
            ) : (
              <ScheduleRowEditor key={`${kind}-${rows.find((r) => r.kind === kind)?.id ?? "new"}`} path={path} kind={kind} saved={rows.find((r) => r.kind === kind)} onSaved={() => void load()} />
            ),
          )}
      </CardBody>
    </Card>
  );
}
