// The agent run going on in one game right now, if any (for screens other
// than Build, which show it without its live steps).
import { useEffect, useState } from "react";
import { core, type SessionProgress, type SessionStatus } from "./core";

const OPEN: SessionStatus[] = ["queued", "running", "waiting_tool", "waiting_approval", "paused"];

export function useAgentRun(path: string): SessionProgress | null {
  const [run, setRun] = useState<SessionProgress | null>(null);
  useEffect(() => {
    let alive = true;
    const look = () =>
      Promise.all([core.projectId(path), core.listSessions()]).then(
        ([id, list]) => alive && setRun(list.sessions.find((s) => s.projectId === id && OPEN.includes(s.status)) ?? null),
        () => undefined,
      );
    void look();
    const timer = setInterval(look, 5000);
    return () => {
      alive = false;
      clearInterval(timer);
    };
  }, [path]);
  return run;
}
