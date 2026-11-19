// Project ideas (portfolio/ideas/*.md) scored with the criteria in
// portfolio/criteria.json, as explained in portfolio/CRITERIA.md.

import { existsSync, readFileSync, readdirSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import type { Criteria, Idea, IdeaVerdict, PillarScore, ToyStatus } from "../shared/types.js";
import { ROOT } from "./repo.js";

// Minimal front matter: "key: value" lines, and one level of nested maps
// ("key:" followed by indented "child: value" lines).
export function frontMatter(markdown: string): { data: Record<string, unknown>; body: string } {
  const match = /^---\r?\n([\s\S]*?)\r?\n---\r?\n?([\s\S]*)$/.exec(markdown);
  if (!match) return { data: {}, body: markdown };
  const data: Record<string, unknown> = {};
  let parent: Record<string, unknown> | null = null;
  for (const line of match[1].split(/\r?\n/)) {
    if (!line.trim() || line.trim().startsWith("#")) continue;
    const nested = /^\s+([\w-]+):\s*(.*)$/.exec(line);
    const top = /^([\w-]+):\s*(.*)$/.exec(line);
    if (nested && parent) {
      parent[nested[1]] = parseValue(nested[2]);
    } else if (top) {
      if (top[2] === "") {
        parent = {};
        data[top[1]] = parent;
      } else {
        parent = null;
        data[top[1]] = parseValue(top[2]);
      }
    }
  }
  return { data, body: match[2] };
}

function parseValue(raw: string): unknown {
  const value = raw.replace(/\s+#.*$/, "").trim();
  if (/^-?\d+(\.\d+)?$/.test(value)) return Number(value);
  if (value === "yes" || value === "true") return true;
  if (value === "no" || value === "false") return false;
  return value;
}

function clamped(criteria: Criteria, scores: Record<string, number>, id: string): number {
  return Math.min(Math.max(Number(scores[id] ?? 0), 0), criteria.maxScore ?? 3);
}

export function scoreIdea(criteria: Criteria, scores: Record<string, number>): number {
  const top = criteria.maxScore ?? 3;
  let total = 0;
  for (const criterion of criteria.criteria) total += (criterion.weight * clamped(criteria, scores, criterion.id)) / top;
  return Math.round(total * 10) / 10;
}

// Criteria scored below their own minimum (v3 gates), by name.
export function failedCriteria(criteria: Criteria, scores: Record<string, number>): string[] {
  return criteria.criteria
    .filter((criterion) => criterion.min !== undefined && clamped(criteria, scores, criterion.id) < criterion.min)
    .map((criterion) => criterion.name);
}

// Points per pillar; a pillar passes with at least `gate` of its points and
// with none of its criteria below their own minimum.
export function pillarScores(criteria: Criteria, scores: Record<string, number>): PillarScore[] {
  const top = criteria.maxScore ?? 3;
  return criteria.pillars.map((pillar) => {
    let points = 0;
    let max = 0;
    let belowMinimum = false;
    for (const criterion of criteria.criteria) {
      if (criterion.pillar !== pillar.id) continue;
      const value = clamped(criteria, scores, criterion.id);
      points += (criterion.weight * value) / top;
      max += criterion.weight;
      if (criterion.min !== undefined && value < criterion.min) belowMinimum = true;
    }
    points = Math.round(points * 10) / 10;
    return { id: pillar.id, name: pillar.name, points, max, passed: !belowMinimum && points >= max * criteria.gate - 1e-9 };
  });
}

// A failed requirement blocks; below the review line is a discard; the top
// band needs every gate; everything else is a review. Since v3 the top band
// ("prototype") means the idea earns a toy test, not a full prototype.
export function judgeIdea(
  criteria: Criteria,
  score: number,
  failed: string[],
  failedGates: string[] = [],
): IdeaVerdict {
  if (failed.length > 0) return "blocked";
  if (score < criteria.thresholds.review) return "discard";
  if (score >= criteria.thresholds.prototype && failedGates.length === 0) return "prototype";
  return "review";
}

// Toy test state from the "Teste de brinquedo" section: a result line that
// says it passed or not, else whether a toy under toys/ is described.
export function toyStatus(body: string): ToyStatus {
  const section = /##\s+Teste de brinquedo\s*\r?\n([\s\S]*?)(?=\r?\n##\s|$)/.exec(body)?.[1] ?? "";
  const results = section.match(/Resultado[^\n]*/gi) ?? [];
  const last = results[results.length - 1] ?? "";
  if (/n[ãa]o passou|reprovad/i.test(last)) return "failed";
  if (/passou/i.test(last)) return "passed";
  return /toys\//.test(section) ? "built" : "none";
}

export function parseIdea(criteria: Criteria, file: string, markdown: string): Idea {
  const { data, body } = frontMatter(markdown);
  const requirements = (data.requirements ?? {}) as Record<string, boolean>;
  const scores = (data.scores ?? {}) as Record<string, number>;
  const failed = criteria.requirements.filter((requirement) => requirements[requirement.id] !== true).map((r) => r.id);
  const missingScores = criteria.criteria.filter((criterion) => scores[criterion.id] === undefined).map((c) => c.id);
  const score = scoreIdea(criteria, scores);
  const pillars = pillarScores(criteria, scores);
  const below = failedCriteria(criteria, scores);
  const failedGates = [
    ...pillars.filter((pillar) => !pillar.passed && criteria.gate > 0).map((pillar) => pillar.name),
    ...below,
  ].filter((name, index, all) => all.indexOf(name) === index);
  const prediction: Record<string, string> = {};
  for (const [key, value] of Object.entries((data.prediction ?? {}) as Record<string, unknown>))
    prediction[key] = String(value);
  const hook = /##\s+Gancho\s*\r?\n+([^\n#][^\n]*)/.exec(body)?.[1]?.trim() ?? null;
  return {
    file,
    id: String(data.id ?? file.replace(/\.md$/, "")),
    name: String(data.name ?? file),
    status: String(data.status ?? "candidate"),
    slot: data.slot ? String(data.slot) : null,
    genre: data.genre ? String(data.genre) : null,
    date: data.date ? String(data.date) : null,
    hook,
    requirements,
    failedRequirements: failed,
    scores,
    missingScores,
    score,
    pillars,
    failedGates,
    viability: data.viability ? String(data.viability) : null,
    prediction,
    verdict: judgeIdea(criteria, score, failed, failedGates),
    toy: toyStatus(body),
    body,
  };
}

export function readCriteria(): Criteria {
  return JSON.parse(readFileSync(join(ROOT, "portfolio", "criteria.json"), "utf8")) as Criteria;
}

export function readIdeas(): Idea[] {
  const folder = join(ROOT, "portfolio", "ideas");
  if (!existsSync(folder)) return [];
  const criteria = readCriteria();
  return readdirSync(folder)
    .filter((file) => file.endsWith(".md") && file !== "TEMPLATE.md")
    .map((file) => parseIdea(criteria, file, readFileSync(join(folder, file), "utf8")))
    .sort((a, b) => b.score - a.score);
}

export function readKnowledge(): { market: string | null; criteriaDoc: string | null } {
  const read = (path: string) => {
    const full = join(ROOT, path);
    return existsSync(full) ? readFileSync(full, "utf8") : null;
  };
  return { market: read("portfolio/MARKET.md"), criteriaDoc: read("portfolio/CRITERIA.md") };
}

export type IdeaStatusChange = "rejected" | "candidate";

// Returns the idea file with a new status in its front matter and a dated
// line appended to its "Decisão" section. Pure: the caller writes the file.
export function withStatus(markdown: string, status: IdeaStatusChange, reason: string, day: string): string {
  const note = reason.replace(/\s+/g, " ").trim();
  if (!/^---\r?\n[\s\S]*?\r?\n---/.test(markdown)) throw new Error("Idea file has no front matter");
  let text = markdown.replace(/^(---\r?\n[\s\S]*?)^status:.*$/m, `$1status: ${status}`);
  if (!/^status: /m.test(text)) text = text.replace(/^---\r?\n/, `---\nstatus: ${status}\n`);
  const line =
    status === "rejected"
      ? `${day}: descartada pelo usuário na plataforma. Motivo: ${note}`
      : `${day}: reativada pelo usuário na plataforma${note ? `. ${note}` : "."}`;
  const trimmed = text.replace(/\s+$/, "");
  return /^## Decisão\s*$/m.test(trimmed) ? `${trimmed}\n\n${line}\n` : `${trimmed}\n\n## Decisão\n\n${line}\n`;
}

// Changes an idea's status on disk. The id must match an existing idea file,
// so a request can never name an arbitrary path.
export function setIdeaStatus(id: string, status: IdeaStatusChange, reason: string): Idea {
  const idea = readIdeas().find((entry) => entry.id === id);
  if (!idea) throw new Error(`Unknown idea "${id}"`);
  const note = reason.replace(/\s+/g, " ").trim().slice(0, 500);
  if (status === "rejected" && note.length < 3) throw new Error("Diga o motivo do descarte");
  const path = join(ROOT, "portfolio", "ideas", idea.file);
  writeFileSync(path, withStatus(readFileSync(path, "utf8"), status, note, new Date().toISOString().slice(0, 10)));
  return readIdeas().find((entry) => entry.id === id) as Idea;
}
