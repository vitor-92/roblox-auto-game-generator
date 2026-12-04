import { invoke } from "@tauri-apps/api/core";
import { useEffect, useState } from "react";
import { Clips, type AutoStatus, type SceneRequest } from "../../../../platform/web/src/pages/Clips";
import { useLanguage } from "../language";
import { core, type ProjectRow, type SessionStatus } from "../core";
import { offerTask } from "../handoff";
import { projectHref } from "../routes";
import { Button, Card, CardBody } from "../ui";

interface Connection {
  origin: string;
  key: string;
}

interface StudyCheck {
  needsStudy: boolean;
  reason: "missing" | "changed" | "current";
}

/** A study of the game by the agent, before its clips are recorded (kept across visits to this page). */
interface Study {
  session: string;
  path: string;
  count: number;
  prompt: string;
  game: string;
}

const OPEN: SessionStatus[] = ["queued", "running", "waiting_tool", "waiting_approval", "paused"];
let study: Study | undefined;

function studying(current: Study, detail: string): AutoStatus {
  return { state: "running", step: "studying", path: current.path, game: current.game, count: current.count, segment: 0, segments: 0, detail };
}

export function TikTok({ projects }: { projects: ProjectRow[] | null }) {
  const { t } = useLanguage();
  const [connection, setConnection] = useState<Connection>();
  const [error, setError] = useState("");
  const [attempt, retry] = useState(0);
  useEffect(() => {
    let current = true;
    setError("");
    void invoke<Connection>("start_clips").then(
      (value) => { if (current) setConnection(value); },
      (reason) => { if (current) setError(String(reason)); },
    );
    return () => { current = false; };
  }, [attempt]);
  if (!connection) return <Card><CardBody>
    <h1 className="text-2xl font-semibold">{t("tiktok.title")}</h1>
    <p className="mt-2 text-sm" role={error ? "alert" : "status"}>{error || t("tiktok.starting")}</p>
    {error && <Button className="mt-3" onClick={() => retry((value) => value + 1)}>{t("common.retry")}</Button>}
  </CardBody></Card>;
  const existing = projects?.filter((project) => project.exists) ?? [];
  const games = existing.map((project) => ({ name: project.name, path: project.path })).sort((a, b) => a.name.localeCompare(b.name));
  const record = (path: string, count: number, prompt: string) => invoke<AutoStatus>("showcase_start", { path, count, prompt: prompt || null });

  /** Generate: the agent studies the game first when it has no scenes yet or its code changed. */
  async function start(path: string, count: number, prompt: string): Promise<AutoStatus> {
    const check = await invoke<StudyCheck>("showcase_study_check", { path });
    if (!check.needsStudy) return record(path, count, prompt);
    const game = games.find((item) => item.path === path)?.name ?? "";
    let session: string;
    try {
      session = (await core.startSession(t("tiktok.showcaseTask"), "showcase_study", path)).id;
    } catch (reason) {
      // No agent here (signed out, no plan): scenes studied before still record;
      // a game never studied does not (no generic walker: every scene is planned for its game).
      if (check.reason === "changed") return record(path, count, prompt);
      throw new Error(`O PilotBlox precisa estudar este jogo antes de gravar, e o agente não pôde começar: ${String(reason instanceof Error ? reason.message : reason)}`);
    }
    study = { session, path, count, prompt, game };
    return studying(study, "");
  }

  async function status(): Promise<AutoStatus> {
    const current = study;
    if (!current) return invoke<AutoStatus>("showcase_status");
    const progress = await core.sessionProgress(current.session);
    if (OPEN.includes(progress.status)) {
      const takes = progress.steps.filter((step) => step.tool === "showcase_take").length;
      return studying(current, takes ? `${takes} ${takes === 1 ? "tomada testada" : "tomadas testadas"}.` : "");
    }
    study = undefined;
    const ready = progress.status === "done" && await invoke<boolean>("showcase_studied", { path: current.path });
    if (ready) return record(current.path, current.count, current.prompt);
    return {
      ...studying(current, ""), state: "failed",
      error: `O estudo do jogo terminou sem um roteiro de cenas.${progress.finalText ? ` ${progress.finalText.slice(0, 400)}` : ""}`,
    };
  }

  async function cancel(): Promise<AutoStatus> {
    const current = study;
    if (!current) return invoke<AutoStatus>("showcase_cancel");
    study = undefined;
    await core.stopSession(current.session).catch(() => undefined);
    return { ...studying(current, ""), state: "cancelled" };
  }

  return <Clips data={null} desktop={{
    ...connection,
    projects: [...new Set(existing.map((project) => project.name))].sort(),
    openBrowser: (url) => invoke("open_clips_link", { url }),
    automatic: {
      games, start, status, cancel,
      // One scene again (its buttons): the session records it, after the agent fixes it when asked.
      scene: (path: string, scene: string, request: SceneRequest) => invoke<AutoStatus>("showcase_start", {
        path, count: 1, prompt: null, scene, fix: request.fix, hint: request.hint?.trim() || null,
        recording: request.recording, clip: request.clip ?? null,
      }),
      askShowcase: async (path) => {
        const request = t("tiktok.showcaseTask");
        try {
          await core.startSession(request, "showcase_study", path);
        } catch {
          offerTask(path, request, "showcase_study");
        }
        window.location.hash = projectHref(path, "build");
      },
    },
  }} />;
}
