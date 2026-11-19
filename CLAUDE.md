# autogaming

AI-run portfolio of original Roblox games. Claude Code (in VSCode) is the orchestrator: it designs, builds, publishes, reads metrics and evolves the games. No external API or backend yet; all state lives in this repo.

## Layout

- `portfolio/slots.json` — registry of universes. Source of truth for which game lives in which slot and its status (`empty`, `planned`, `building`, `private-test`, `live`, `dead`).
- `games/<nn-name>/` — one Rojo project per game (`01-star-garden`, `04-nonsenseauto`...). The folder name is the game's id everywhere: in `portfolio/slots.json` (`slot`), scripts, the platform and build outputs. Games 01 to 03 were built here on the shared base (`src/server`, `src/client`, `src/shared`, design in `PLAN.md`). Game 06 (`06-bait-buddy`, 2026-11-19) is on the shared base too and grew from its toy tests. Games 04 and 05 were imported from their own repositories on 2026-11-17 and are self-contained: they do not use `shared/`, keep their own `CLAUDE.md` (read it before working on them), `selene.toml`, `stylua.toml`, plan in `docs/PLANO.md` and tooling.
- `portfolio/PLAN.md` — monetization rules, shared modules, metrics and build order common to all games. Read it and the game's `PLAN.md` before working on a game.
- `shared/src/` — server code reused by every game, mounted at `ServerStorage.Common`. Put anything needed by two or more games here.
- `shared/client/` — code reused by every game that clients must reach (UI, deterministic `Rng`), mounted at `ReplicatedStorage.CommonClient`; the server can require it too. Never put secrets or server-only logic here; clients can read it.
- `portfolio/MARKET.md` — Roblox market data (dated, sourced, with confidence) and what it changes for us. `portfolio/CRITERIA.md` (+ machine-readable `portfolio/criteria.json`) — how new projects are chosen (v3, 2026-11-19, after the audit in `portfolio/audits/`): hard requirements, nine criteria scored 0-4 (3 is the most a concept gets on paper; 4 needs evidence), gates on four of them (genre, core action, empty server, execution risk), score 0-100, scoring anchors, a calibration table against real Roblox games, and lessons from our own games. The score does not pick prototypes: it picks which ideas earn a 2-3 day toy test (`toys/<id>/`), and the toy test decides. Idea scores are given blind by fresh agents (reports in `portfolio/scores/<date>/`), not by whoever proposed the idea; any change to the criteria must be rechecked against the calibration table. `portfolio/ideas/<id>.md` — one file per idea (from `TEMPLATE.md`), scored; the platform ranks them.
- `portfolio/STATE.md` and `games/<nn-name>/STATE.md` — living state: current focus, task lists, bugs, experiments, metric snapshots, items waiting on the user.
- `.claude/skills/cycle/` — the `/cycle` skill: one autonomous work cycle (pick task, implement, validate, publish saved, record state).
- `.claude/skills/idea-new/` and `.claude/skills/idea-review/` — `/idea-new [n] [theme]` proposes game ideas and writes their files; `/idea-review <id> [focus]` improves a weak idea. Both score through `portfolio/BLIND_SCORING.md`: `npm run blind -- <id>` (in `platform/`) writes a copy without scores or prices to `build/blind/`, fresh agents score it from the anchors and the market data, and `npm run scores [-- --apply]` takes the median of their reports. The platform's idea prompts call these skills.
- `scripts/publish.ps1` — lint, build and publish one game through Open Cloud (argument: the game's folder name).
- `scripts/metrics.ps1 <nn-name> [-Days N]` — daily metrics JSON (players, sessions, retention, Robux, events, errors) read from the game's `<gameKey>_metrics_v1` DataStore.
- `platform/` — local web platform to manage the portfolio (dashboard, decision engine, prompt generator); plan in `platform/PLAN.md`. Decision thresholds in `platform/rules.json` mirror the criteria table in `portfolio/PLAN.md`; change both together. The platform's only write to the repository is an idea's status (discard or reactivate from the Ideas tab): it edits `status` and appends a dated line to "Decisão" in `portfolio/ideas/<id>.md`, without committing; if `git status` shows such a change, it was the user's decision. Metric snapshots of settled days are cached in `portfolio/metrics/<nn-name>/<day>.json`.
- `toys/<idea-id>/` — toy tests: one small Rojo project per idea with only its 30-second action in grey shapes, no shop, no progression, no saving (see "Teste de brinquedo" in `portfolio/CRITERIA.md`). Each has its own `servePort` (stampede-valley 34891, bait-buddy 34892, bait-buddy-duo 34893; the duo toy runs on the server and reuses `Fishing` and `Bots` from `toys/bait-buddy/`) and a `run.spec.luau` for its pure rules.
- `build/` — generated place files, git-ignored.

## Commands

- Build: `rojo build games/<nn-name> -o build/<nn-name>.rbxl`
- Toy test: `rojo build toys/<id> -o build/toy-<id>.rbxl` (or `rojo serve toys/<id>` into an empty Baseplate), `lune run toys/<id>/run.spec`; lint and format with `selene toys` and `stylua toys`
- Lint: `selene games shared` (covers the games on the shared base, `shared/src` and `shared/client`; imported games are excluded in `selene.toml` and linted from their own folder with `selene src`)
- Format: `stylua games shared tests` (imported games are in `.styluaignore`; format them from their own folder with `stylua src`)
- Live sync to Studio: `rojo serve games/<nn-name>` — each slot has its own port (`servePort` in its project file: 01-star-garden 34881, 02-daily-tower 34882, 03-rocket-yard 34883, 04-nonsenseauto 34884, 05-hortigang 34885, 06-bait-buddy 34886) so it never collides with other Rojo projects on the default 34872; the Studio plugin must use the same port. Test in an empty local Baseplate, not the published place (an open published place blocks Open Cloud publishing with 409)
- Economy sim (Star Garden, 01-star-garden): `lune run tools/economy-sim/stargarden [minutes]` — rerun after any balance change in `games/01-star-garden/src/shared/Config.luau`; `tests/StarGardenEconomy.spec.luau` locks the pacing targets
- Test: `lune run tests/run` (pure Luau modules of games 01 to 03 and the shared base; register new specs in `tests/run.luau`). HortiGang has its own suite: from `games/05-hortigang`, `lune run tests/run`, `lune run tests/server/scenarios`, `lune run tests/syntax` (see its `CLAUDE.md`)
- Publish: `./scripts/publish.ps1 <nn-name> -VersionType saved|published` (needs `ROBLOX_API_KEY` with access to that game's universe)
- Game page: `./scripts/game-page.ps1 <nn-name> [-Public] [-SkipImages]` uploads the icon and thumbnails listed in `games/<nn-name>/page.json` through Open Cloud (Open Use images, then the start place's `icon` and `previews`), and sets name, description, their translations and visibility with the cookie (Open Cloud keeps those read-only). Going public fails until the user completes the Maturity & Compliance questionnaire in the Creator Dashboard (no API).
- Developer products: `./scripts/create-products.ps1 <nn-name>` creates the products listed in `games/<nn-name>/products.json` through Open Cloud (API key, never the cookie), reuses ones that already exist by name, and writes `products.ids.json`; copy the ids into the game's shop config (the user allowed creating products on 2026-11-19)
- Studio MCP: `.mcp.json` at the repository root configures the `Roblox_Studio` MCP server (Play/Stop, Output, `execute_luau`, screenshots), brought from the nonsenseauto repository; it needs the user's approval when the session starts
- Platform (in `platform/`): `npm run dev` (web on http://127.0.0.1:5310, API on 4310, localhost only), `npm test`, `npx tsc --noEmit`, `npm run snapshot` (save metric history of games with players)

## Memory (Engram, on trial since 2026-11-17)

You have access to Engram persistent memory via MCP tools (mem_save, mem_search, mem_session_summary, etc.), registered for this project in `.mcp.json` (binary `engram` 3.7.2 in `C:\Users\vitor\bin`, data in `~/.engram`, project `autogaming`).

- Save proactively after significant work — don't wait to be asked.
- After any compaction or context reset, first persist the injected summary with `mem_session_summary`. Request `mem_context` only if additional context is needed.
- Repository files stay the source of truth (`STATE.md`, plans, ideas); Engram holds what does not belong in them: decisions in progress, user preferences, dead ends tried and why. Never store secrets or the API key.

## Rules

- Work only inside the slots in `portfolio/slots.json`. Claude may create a new universe (user's permission, 2026-11-18) when an idea the user chose needs a slot and none is `empty` or `dead`, up to 10 universes in total. Create it with `./scripts/create-universe.ps1 "<Game Name>"`, which calls the Roblox web endpoint behind the Creator Hub's "Create Experience" button with the account cookie (`ROBLOX_COOKIE` in `.env`; the user allowed this on 2026-11-19 because Open Cloud has no endpoint for it and the Studio MCP cannot drive the publish dialog), or let the user do File > Publish to Roblox in Studio. The experience stays private. The cookie is used only by that script, to create and name universes, and by `./scripts/game-page.ps1 <nn-name> [-Public]` (user's permission, 2026-11-19), for the game page steps Open Cloud refuses: name, description, their translations, and making the experience public when the user asks for it. Never print, log, copy or commit it, and never use it for anything else (publishing, metrics, products, icons and thumbnails go through Open Cloud with `ROBLOX_API_KEY`). Then add it to `portfolio/slots.json` with the next number and its own `servePort`. The user said on 2026-11-18 that `ROBLOX_API_KEY` already has every permission it needs; if publishing or metrics on the new universe fail with 401 or 403, ask the user to add that universe to the key (Claude cannot manage API keys). Recycling a `dead` slot comes before creating one.
- Games must be original. Working inside a genre is fine; copying a specific existing game's name, characters, art or levels is not.
- New project concepts follow `portfolio/CRITERIA.md` and are written as `portfolio/ideas/<id>.md`; game text is written in English (base language), with Portuguese and Spanish translations before launch.
- Build and lint must pass before any publish.
- Publishing as `published` (live to players) and anything that spends Robux need the user's confirmation.
- Prefix DataStore names with the game name and a version, because a recycled slot keeps the old universe data.
- Every game logs through `Telemetry` so metrics are comparable across the portfolio.
- Never commit the API key; it lives in the `ROBLOX_API_KEY` environment variable.
