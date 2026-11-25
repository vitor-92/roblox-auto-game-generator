// A short name for a past agent run, from the request it was given: the
// roadmap step it worked on, the first version of the game, or the first line
// of a free request. The prefixes come from the app's own request texts (in
// the language the run was asked in).

import type { MessageKey } from "./i18n";

export type RunLabel = { kind: "step" | "first" | "free"; text: string };

/** The text of a template before its first placeholder (`marker` stands in for every placeholder). */
export function prefixOf(filled: string, marker: string): string {
  const at = filled.indexOf(marker);
  return (at >= 0 ? filled.slice(0, at) : filled).trim();
}

type Translate = (key: MessageKey, params?: Record<string, string | number>) => string;

/** A run's short name in the app's language: the step's title, "first version", or the request's first line. */
export function nameOfRun(task: string, t: Translate): string {
  const marker = "\u0001";
  const roadmapPrefix = prefixOf(t("roadmap.task", { title: marker, detail: "" }), marker);
  const firstBuildLine = t("ideas.buildTask", { title: marker, pitch: "", coreAction: "", firstMinute: "", loop: "", shop: "" }).split("\n")[0];
  const label = runLabel(task, roadmapPrefix, firstBuildLine);
  return label.kind === "first" ? t("agent.run.first") : label.text;
}

export function runLabel(task: string, roadmapPrefix: string, firstBuildLine: string): RunLabel {
  const text = task.trim();
  if (firstBuildLine && text.startsWith(firstBuildLine)) return { kind: "first", text: "" };
  if (roadmapPrefix && text.startsWith(roadmapPrefix)) {
    const rest = text.slice(roadmapPrefix.length).trim();
    const title = rest.split(/\.\s/)[0].replace(/\.$/, "").trim();
    if (title) return { kind: "step", text: title };
  }
  return { kind: "free", text: text.split(/\r?\n/)[0] };
}
