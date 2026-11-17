// Reads the portfolio straight from the repository files: the slot
// registry, each game's STATE.md and PLAN.md, and portfolio/STATE.md.

import { existsSync, readFileSync } from "node:fs";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";
import type { GameState, PortfolioState, Slot, Task } from "../shared/types.js";

export const ROOT = resolve(dirname(fileURLToPath(import.meta.url)), "..", "..");

function readText(path: string): string | null {
  const full = join(ROOT, path);
  return existsSync(full) ? readFileSync(full, "utf8") : null;
}

export function readSlots(): Slot[] {
  const text = readText("portfolio/slots.json");
  if (!text) return [];
  return (JSON.parse(text) as { slots: Slot[] }).slots;
}

// Splits markdown into "## Heading" sections (heading -> body lines).
export function sections(markdown: string): Map<string, string[]> {
  const result = new Map<string, string[]>();
  let current = "";
  result.set(current, []);
  for (const line of markdown.split(/\r?\n/)) {
    const heading = /^##\s+(.+?)\s*$/.exec(line);
    if (heading) {
      current = heading[1];
      result.set(current, []);
    } else {
      result.get(current)!.push(line);
    }
  }
  return result;
}

// Top-level bullets ("- ..."), joining wrapped continuation lines.
export function bullets(lines: string[]): string[] {
  const items: string[] = [];
  for (const line of lines) {
    if (/^- /.test(line)) items.push(line.slice(2).trim());
    else if (/^\s+\S/.test(line) && items.length > 0) items[items.length - 1] += " " + line.trim();
  }
  return items;
}

export function parseTasks(lines: string[]): Task[] {
  return bullets(lines)
    .map((item) => /^\[( |x)\]\s+(.*)$/i.exec(item))
    .filter((match): match is RegExpExecArray => match !== null)
    .map((match) => ({ done: match[1].toLowerCase() === "x", text: match[2] }));
}

function meaningful(items: string[]): string[] {
  return items.filter((item) => !/^nenhum/i.test(item));
}

export function parseGameState(markdown: string): GameState {
  const parts = sections(markdown);
  const intro = parts.get("") ?? [];
  const milestoneLine = intro.find((line) => /^Marco atual:|^Fase:/.test(line)) ?? null;
  const bugLines = (parts.get("Bugs") ?? []).filter((line) => !/^Nenhum/i.test(line.trim()));
  return {
    milestone: milestoneLine,
    tasks: parseTasks(parts.get("Tarefas") ?? []),
    bugs: meaningful(bullets(bugLines)).filter((bug) => !/^Resolvido|^Corrigido/i.test(bug)),
    experiments: meaningful(bullets(parts.get("Experimentos") ?? [])),
    notVerified: bullets(parts.get("Não verificado no Studio") ?? []),
  };
}

export function parsePortfolioState(markdown: string): PortfolioState {
  const parts = sections(markdown);
  const focus = (parts.get("Foco atual") ?? []).filter((line) => line.trim() !== "").join("\n");
  return {
    focus: focus || null,
    waitingOnHuman: bullets(parts.get("Aguardando humano") ?? []),
    decisions: bullets(parts.get("Decisões") ?? []),
  };
}

export function readGameState(slot: string): GameState | null {
  const text = readText(`games/${slot}/STATE.md`);
  return text ? parseGameState(text) : null;
}

// Imported games keep their plan in docs/PLANO.md.
export function readGamePlan(slot: string): string | null {
  return readText(`games/${slot}/PLAN.md`) ?? readText(`games/${slot}/docs/PLANO.md`);
}

export function readPortfolioState(): PortfolioState {
  const text = readText("portfolio/STATE.md");
  return text ? parsePortfolioState(text) : { focus: null, waitingOnHuman: [], decisions: [] };
}
