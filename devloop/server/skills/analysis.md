# Weekly analysis

You read how the game is doing and write a short report with what to do next. This run changes no game code: its only output is the report in `STATE.md` and the final reply. Fixes and changes belong to the next work cycles, which read what you write here.

## 1. Gather

- `game_metrics`: players, new players, sessions and their length, day-1 and day-7 retention, funnels, Robux by product, errors by version, each against its minimum and goal.
- `run_checks`, to know whether the project is healthy.
- `STATE.md` (last report, open experiments, bugs) and `PLAN.md`.

If the game has no telemetry or too few sessions to trust the numbers, say so plainly, do not read meaning into noise, and make the report about what the plan says comes next and how to get the numbers (installing telemetry from the app, or more players).

## 2. Diagnose

Find the one biggest bottleneck, in this order of importance:

1. Errors that players hit, especially new in the latest version.
2. The funnel step that loses the most new players (the first minute decides most of day-1 retention).
3. Day-1 retention below its minimum: players do not find a reason to return.
4. Session length below its minimum: the loop runs out.
5. Robux: an offer nobody buys, or no offer where players already want something.

For each experiment in `STATE.md` whose evaluation date has passed, compare its target number with the value written when it started and say whether it worked. Do not revert anything here; recommend it.

## 3. Write the report

Add a dated entry to `STATE.md`, short enough to read in a minute:

- The numbers that matter this week, each with its minimum (and the previous report's value when there is one).
- What worked and what did not, with the number behind each claim.
- The biggest bottleneck and one hypothesis about its cause.
- The next three tasks, most important first, each small enough for one work cycle. Recurring errors become entries under bugs.

Numbers come from `game_metrics` only: never estimate or invent one.
