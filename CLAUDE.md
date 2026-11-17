# autogaming

AI-run portfolio of original Roblox games. Claude Code (in VSCode) is the orchestrator: it designs, builds, publishes, reads metrics and evolves the games. No external API or backend yet; all state lives in this repo.

## Layout

- `portfolio/slots.json` — registry of universes. Source of truth for which game lives in which slot and its status (`empty`, `planned`, `building`, `private-test`, `live`, `dead`).
- `games/<slot>/` — one Rojo project per slot (`src/server`, `src/client`, `src/shared`), with its design in `PLAN.md`.
- `portfolio/PLAN.md` — monetization rules, shared modules, metrics and build order common to all games. Read it and the game's `PLAN.md` before working on a game.
- `shared/src/` — server code reused by every game, mounted at `ServerStorage.Common`. Put anything needed by two or more games here.
- `shared/client/` — code reused by every game that clients must reach (UI, deterministic `Rng`), mounted at `ReplicatedStorage.CommonClient`; the server can require it too. Never put secrets or server-only logic here; clients can read it.
- `portfolio/MARKET.md` — Roblox market data (dated, sourced, with confidence) and what it changes for us. `portfolio/CRITERIA.md` (+ machine-readable `portfolio/criteria.json`) — how new projects are chosen (v2): hard requirements, nine criteria in three pillars (acquisition, retention, revenue) with a 40% gate per pillar, score 0-100, viability A/B/C outside the score, scoring anchors, a calibration table against real Roblox games, and lessons from our own games. Idea scores are given blind by a fresh agent, not by whoever proposed the idea; any change to the criteria must be rechecked against the calibration table. `portfolio/ideas/<id>.md` — one file per idea (from `TEMPLATE.md`), scored; the platform ranks them.
- `portfolio/STATE.md` and `games/<slot>/STATE.md` — living state: current focus, task lists, bugs, experiments, metric snapshots, items waiting on the user.
- `.claude/skills/cycle/` — the `/cycle` skill: one autonomous work cycle (pick task, implement, validate, publish saved, record state).
- `.claude/skills/idea-new/` and `.claude/skills/idea-review/` — `/idea-new [n] [theme]` proposes game ideas and writes their files; `/idea-review <id> [focus]` improves a weak idea. Both score through `portfolio/BLIND_SCORING.md`: `npm run blind -- <id>` (in `platform/`) writes a score-free copy to `build/blind/`, and a fresh agent scores it from the anchors. The platform's idea prompts call these skills.
- `scripts/publish.ps1` — lint, build and publish one slot through Open Cloud.
- `scripts/metrics.ps1 <slot> [-Days N]` — daily metrics JSON (players, sessions, retention, Robux, events, errors) read from the game's `<gameKey>_metrics_v1` DataStore.
- `platform/` — local web platform to manage the portfolio (dashboard, decision engine, prompt generator); plan in `platform/PLAN.md`. Decision thresholds in `platform/rules.json` mirror the criteria table in `portfolio/PLAN.md`; change both together. Metric snapshots of settled days are cached in `portfolio/metrics/<slot>/<day>.json`.
- `build/` — generated place files, git-ignored.

## Commands

- Build: `rojo build games/<slot> -o build/<slot>.rbxl`
- Lint: `selene games shared` (covers `shared/src` and `shared/client`)
- Format: `stylua games shared tests`
- Live sync to Studio: `rojo serve games/<slot>` — each slot has its own port (`servePort` in its project file: slot-01 34881, slot-02 34882, slot-03 34883) so it never collides with other Rojo projects on the default 34872; the Studio plugin must use the same port. Test in an empty local Baseplate, not the published place (an open published place blocks Open Cloud publishing with 409)
- Economy sim (Star Garden, slot-01): `lune run tools/economy-sim/stargarden [minutes]` — rerun after any balance change in `games/slot-01/src/shared/Config.luau`; `tests/StarGardenEconomy.spec.luau` locks the pacing targets
- Test: `lune run tests/run` (pure Luau modules only; register new specs in `tests/run.luau`)
- Publish: `./scripts/publish.ps1 <slot> -VersionType saved|published` (needs `ROBLOX_API_KEY`)
- Platform (in `platform/`): `npm run dev` (web on http://127.0.0.1:5310, API on 4310, localhost only), `npm test`, `npx tsc --noEmit`, `npm run snapshot` (save metric history of games with players)

## Rules

- Universes are created by hand; never try to create one. Work only inside the slots in `portfolio/slots.json`.
- Games must be original. Working inside a genre is fine; copying a specific existing game's name, characters, art or levels is not.
- New project concepts follow `portfolio/CRITERIA.md` and are written as `portfolio/ideas/<id>.md`; game text is written in English (base language), with Portuguese and Spanish translations before launch.
- Build and lint must pass before any publish.
- Publishing as `published` (live to players) and anything that spends Robux need the user's confirmation.
- Prefix DataStore names with the game name and a version, because a recycled slot keeps the old universe data.
- Every game logs through `Telemetry` so metrics are comparable across the portfolio.
- Never commit the API key; it lives in the `ROBLOX_API_KEY` environment variable.
