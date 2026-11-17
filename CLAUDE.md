# autogaming

AI-run portfolio of original Roblox games. Claude Code (in VSCode) is the orchestrator: it designs, builds, publishes, reads metrics and evolves the games. No external API or backend yet; all state lives in this repo.

## Layout

- `portfolio/slots.json` — registry of universes. Source of truth for which game lives in which slot and its status (`empty`, `planned`, `building`, `private-test`, `live`, `dead`).
- `games/<slot>/` — one Rojo project per slot (`src/server`, `src/client`, `src/shared`), with its design in `PLAN.md`.
- `portfolio/PLAN.md` — monetization rules, shared modules, metrics and build order common to all games. Read it and the game's `PLAN.md` before working on a game.
- `shared/src/` — server code reused by every game, mounted at `ServerStorage.Common`. Put anything needed by two or more games here.
- `shared/client/` — code reused by every game that clients must reach (UI, deterministic `Rng`), mounted at `ReplicatedStorage.CommonClient`; the server can require it too. Never put secrets or server-only logic here; clients can read it.
- `portfolio/STATE.md` and `games/<slot>/STATE.md` — living state: current focus, task lists, bugs, experiments, metric snapshots, items waiting on the user.
- `.claude/skills/cycle/` — the `/cycle` skill: one autonomous work cycle (pick task, implement, validate, publish saved, record state).
- `scripts/publish.ps1` — lint, build and publish one slot through Open Cloud.
- `scripts/metrics.ps1 <slot> [-Days N]` — daily metrics JSON (players, sessions, retention, Robux, events, errors) read from the game's `<gameKey>_metrics_v1` DataStore.
- `platform/` — web platform to manage the portfolio (dashboard, decision engine, prompt generator); plan in `platform/PLAN.md`, not built yet.
- `build/` — generated place files, git-ignored.

## Commands

- Build: `rojo build games/<slot> -o build/<slot>.rbxl`
- Lint: `selene games shared` (covers `shared/src` and `shared/client`)
- Format: `stylua games shared tests`
- Live sync to Studio: `rojo serve games/<slot>` — each slot has its own port (`servePort` in its project file: slot-01 34881, slot-02 34882, slot-03 34883) so it never collides with other Rojo projects on the default 34872; the Studio plugin must use the same port. Test in an empty local Baseplate, not the published place (an open published place blocks Open Cloud publishing with 409)
- Star Garden balance (slot-01): `tests/StarGarden.spec.luau` checks plant profitability, stock odds and mutation math; rerun `lune run tests/run` after any change in `games/slot-01/src/shared/Config.luau` (a full economy sim is an M2 task)
- Test: `lune run tests/run` (pure Luau modules only; register new specs in `tests/run.luau`)
- Publish: `./scripts/publish.ps1 <slot> -VersionType saved|published` (needs `ROBLOX_API_KEY`)

## Rules

- Universes are created by hand; never try to create one. Work only inside the slots in `portfolio/slots.json`.
- Games must be original. Working inside a genre is fine; copying a specific existing game's name, characters, art or levels is not.
- Build and lint must pass before any publish.
- Publishing as `published` (live to players) and anything that spends Robux need the user's confirmation.
- Prefix DataStore names with the game name and a version, because a recycled slot keeps the old universe data.
- Every game logs through `Telemetry` so metrics are comparable across the portfolio.
- Never commit the API key; it lives in the `ROBLOX_API_KEY` environment variable.
