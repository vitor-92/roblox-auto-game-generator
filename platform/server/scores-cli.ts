// Aggregates the blind scorers' reports for the ideas.
// Usage (in platform/): npm run scores [-- --apply]
// Reads build/blind/scores/<idea-id>.<n>.md (one report per scorer, each ending
// in a line `SCORES: {...}`) and <idea-id>.adv.md (adversarial scorer), takes
// the median per criterion, lowers action/emptyServer/execution to the
// adversarial score when that is lower, and prints one line per idea.
// With --apply it writes the result to `scores:` in portfolio/ideas/<id>.md.

import { existsSync, readFileSync, readdirSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { failedCriteria, readCriteria, scoreIdea } from "./ideas.js";
import { ROOT } from "./repo.js";

export function parseScores(report: string): Record<string, number> | null {
  const lines = report.split(/\r?\n/).filter((line) => /SCORES:\s*\{/.test(line));
  if (lines.length === 0) return null;
  try {
    return JSON.parse(lines[lines.length - 1].replace(/^.*SCORES:\s*/, "").replace(/`+\s*$/, "")) as Record<string, number>;
  } catch {
    return null;
  }
}

// Median of the scorers; with an even count, the lower middle (ties go down).
export function median(values: number[]): number {
  const sorted = [...values].sort((a, b) => a - b);
  return sorted[Math.floor((sorted.length - 1) / 2)];
}

export interface Aggregate {
  id: string;
  scorers: number;
  scores: Record<string, number>;
  spread: Record<string, number>; // max - min per criterion among scorers
  adversary: Record<string, number> | null;
  total: number;
  failed: string[];
}

export function aggregate(folder: string): Aggregate[] {
  const criteria = readCriteria();
  if (!existsSync(folder)) return [];
  const files = readdirSync(folder);
  const ids = [...new Set(files.map((file) => /^(.+)\.(\d+|adv)\.md$/.exec(file)?.[1]).filter(Boolean))] as string[];
  const result: Aggregate[] = [];
  for (const id of ids) {
    const reports = files
      .filter((file) => new RegExp(`^${id}\\.\\d+\\.md$`).test(file))
      .map((file) => parseScores(readFileSync(join(folder, file), "utf8")))
      .filter((scores): scores is Record<string, number> => scores !== null);
    if (reports.length === 0) continue;
    const adversaryFile = join(folder, `${id}.adv.md`);
    const adversary = existsSync(adversaryFile) ? parseScores(readFileSync(adversaryFile, "utf8")) : null;
    const scores: Record<string, number> = {};
    const spread: Record<string, number> = {};
    for (const criterion of criteria.criteria) {
      const values = reports.map((report) => Number(report[criterion.id] ?? 0));
      let value = Math.min(median(values), criteria.paperMax ?? 3);
      if (adversary && adversary[criterion.id] !== undefined) value = Math.min(value, Number(adversary[criterion.id]));
      scores[criterion.id] = value;
      spread[criterion.id] = Math.max(...values) - Math.min(...values);
    }
    result.push({
      id,
      scorers: reports.length,
      scores,
      spread,
      adversary,
      total: scoreIdea(criteria, scores),
      failed: failedCriteria(criteria, scores),
    });
  }
  return result.sort((a, b) => b.total - a.total);
}

// Rewrites the `scores:` block of an idea file; everything else is kept.
export function withScores(markdown: string, scores: Record<string, number>, order: string[]): string {
  const block = "scores:\n" + order.map((id) => `  ${id}: ${scores[id] ?? 0}`).join("\n") + "\n";
  if (!/^scores:\r?\n(?:[ \t]+[\w-]+:.*\r?\n)*/m.test(markdown)) throw new Error("Idea file has no scores block");
  return markdown.replace(/^scores:\r?\n(?:[ \t]+[\w-]+:.*\r?\n)*/m, block);
}

if (process.argv[1] && /scores-cli\.[tj]s$/.test(process.argv[1])) {
  const criteria = readCriteria();
  const order = criteria.criteria.map((criterion) => criterion.id);
  const rows = aggregate(join(ROOT, "build", "blind", "scores"));
  console.log(["id", "n", ...order, "total", "gates", "spread>=2"].join("\t"));
  for (const row of rows) {
    const wide = order.filter((id) => row.spread[id] >= 2);
    console.log(
      [row.id, row.scorers + (row.adversary ? "+adv" : ""), ...order.map((id) => row.scores[id]), row.total, row.failed.join(", ") || "-", wide.join(",") || "-"].join("\t"),
    );
    if (process.argv.includes("--apply")) {
      const path = join(ROOT, "portfolio", "ideas", `${row.id}.md`);
      if (existsSync(path)) writeFileSync(path, withScores(readFileSync(path, "utf8"), row.scores, order));
    }
  }
}
