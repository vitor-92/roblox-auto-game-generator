// Skills: the product's working instructions, kept only on the server
// (`server/skills/*.md`). One skill is loaded per session, never sent to the
// app, and never stored in the session's messages.
import { readFileSync } from "node:fs";
import { resolve } from "node:path";

export const SKILLS_DIR = resolve(import.meta.dirname, "../skills");
export type SkillName = "cycle";

const cache = new Map<SkillName, string>();

export function loadSkill(name: SkillName, dir = SKILLS_DIR): string {
  const cached = cache.get(name);
  if (cached) return cached;
  const text = readFileSync(resolve(dir, `${name}.md`), "utf8");
  cache.set(name, text);
  return text;
}

/** The commit message for a finished cycle: the task's first line, then the agent's summary. */
export function commitMessage(task: string, summary: string): string {
  const firstLine = task.split("\n")[0].trim();
  const title = firstLine.length > 72 ? `${firstLine.slice(0, 69)}...` : firstLine;
  const body = summary.trim().slice(0, 1500);
  return body ? `PilotBlox: ${title}\n\n${body}` : `PilotBlox: ${title}`;
}
