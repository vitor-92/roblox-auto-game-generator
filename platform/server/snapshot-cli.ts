// Saves daily metric snapshots for every game with players into
// portfolio/metrics/<nn-name>/<day>.json (settled days only), so the history
// outlives the game's DataStore. Usage: npm run snapshot [-- days]

import { readMetrics } from "./cloud.js";
import { readSlots } from "./repo.js";

const days = Number(process.argv[2]) || 14;
for (const slot of readSlots()) {
  if (slot.status !== "private-test" && slot.status !== "live") continue;
  try {
    const report = await readMetrics(slot, days);
    const players = report.reduce((total, day) => total + day.players, 0);
    console.log(`${slot.slot} (${slot.game}): ${report.length} days, ${players} player-days`);
  } catch (error) {
    console.error(`${slot.slot}: ${error instanceof Error ? error.message : String(error)}`);
    process.exitCode = 1;
  }
}
