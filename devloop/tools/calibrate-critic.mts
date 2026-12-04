// Dev tool: is the take critique steady enough to be a gate? Scores a fixed set
// of takes several times and reports each take's spread.
// npx tsx ../devloop/tools/calibrate-critic.ts <set.json> <out.json> [runs=3] [parallel=3]
// set.json: [{ name, video, scene: {id,title,hook,seconds}, markers: [{at,label}], metrics?, known? }]
import { readFileSync, writeFileSync } from "node:fs";
import { critiqueTake } from "../../platform/server/clip-media.js";

const [setPath, outPath, runsArg, parallelArg] = process.argv.slice(2);
const set = JSON.parse(readFileSync(setPath, "utf8")) as { name: string; video: string; scene: { id: string; title: string; hook: string; seconds: number }; markers: { at: number; label: string }[]; metrics?: never; known?: number }[];
const runs = Number(runsArg ?? 3);
const parallel = Number(parallelArg ?? 3);
const jobs = set.flatMap((take) => Array.from({ length: runs }, (_, run) => ({ take, run })));
const results: Record<string, { known?: number; runs: unknown[] }> = Object.fromEntries(set.map((take) => [take.name, { known: take.known, runs: [] }]));
let next = 0;
async function worker() {
  while (next < jobs.length) {
    const { take, run } = jobs[next++];
    const started = Date.now();
    try {
      const critique = await critiqueTake(take.video, take.scene, take.markers, { metrics: take.metrics });
      results[take.name].runs.push({ run, ...critique, ms: Date.now() - started });
      console.log(take.name, run, critique.score, critique.by, JSON.stringify(critique).slice(0, 300));
    } catch (error) {
      results[take.name].runs.push({ run, error: String(error) });
      console.log(take.name, run, "error", String(error).slice(0, 200));
    }
  }
}
await Promise.all(Array.from({ length: parallel }, worker));
const table = Object.entries(results).map(([name, { known, runs: list }]) => {
  const scores = (list as { score?: number }[]).map((r) => r.score).filter((s): s is number => typeof s === "number");
  return { name, known, scores, spread: scores.length ? Math.max(...scores) - Math.min(...scores) : null };
});
writeFileSync(outPath, JSON.stringify({ table, results }, null, 1));
console.table(table.map((row) => ({ ...row, scores: row.scores.join(" ") })));
