# Roblox auto game generator

An AI-run studio for original Roblox games, and **PilotBlox**, the desktop product that grew out of it.

The repository has two halves:

1. **The game portfolio.** Claude Code acts as the orchestrator. It proposes game ideas, scores them blind, builds a "toy test" of each promising one, builds the full game, publishes it through Roblox Open Cloud, reads its metrics and decides what to improve, scale or retire. Every decision and its evidence lives in this repository as Markdown and JSON.
2. **PilotBlox** (`devloop/`). It packages that workflow into a subscription desktop app for other Roblox creators. It has a Tauri app with a Rust core, a TypeScript agent server and a website at [pilotblox.com](https://pilotblox.com).

> PilotBlox is an independent product. It is not affiliated with or endorsed by Roblox Corporation.

Since 2026-11-19 PilotBlox is the focus and the game portfolio is paused.

---

## Contents

- [How it works](#how-it-works)
- [Repository layout](#repository-layout)
- [The game portfolio](#the-game-portfolio)
- [PilotBlox](#pilotblox)
- [Getting started](#getting-started)
- [Common commands](#common-commands)
- [Configuration and secrets](#configuration-and-secrets)
- [Conventions](#conventions)
- [Documentation map](#documentation-map)

---

## How it works

```
            ideas (portfolio/ideas)                     Roblox
                  │  blind scoring by fresh agents        ▲   │
                  ▼                                       │   │ metrics (DataStore),
            toy test (toys/<id>)                  publish │   │ public game data
                  │  30-second action, bots, lune specs   │   ▼
                  ▼                                       │
            game (games/<nn-name>)  ──── Open Cloud ──────┘
                  │
                  ▼
            STATE.md / metrics  ──►  platform (dashboard + decision engine)
                                           │  recommendation + ready prompt
                                           ▼
                                     Claude Code (/cycle, /launch, ...)
```

- **Ideas** are scored against `portfolio/CRITERIA.md`: nine criteria, gates and a calibration table built from real Roblox games. The scores come from fresh agents that never see who proposed the idea (`portfolio/BLIND_SCORING.md`).
- **The score does not choose what gets built.** It only chooses which ideas earn a 2-3 day **toy test**: the core action in grey shapes, with no shop, no progression and no saving. The toy test decides.
- **Games** share server and client modules (`shared/`): telemetry, monetization, DataStore helpers and UI. Every game logs through the same `Telemetry` module, so metrics compare across the portfolio.
- **The platform** (`platform/`) is a local dashboard. It reads the repository and the games' metrics, recommends what to do next and generates the prompt to run it. A human approves every decision that matters.

Publishing live and anything that spends Robux always need the owner's confirmation.

---

## Repository layout

| Path | What it is |
|---|---|
| `games/<nn-name>/` | One Rojo project per game. The folder name is the game's id everywhere. |
| `toys/<idea-id>/` | Toy tests: the core action of an idea, with pure rules tested by bots (`run.spec.luau`). |
| `shared/src/` | Server code reused by every game, mounted at `ServerStorage.Common`. |
| `shared/client/` | Client-reachable shared code (UI, deterministic `Rng`), mounted at `ReplicatedStorage.CommonClient`. |
| `portfolio/` | Strategy: `PLAN.md` (monetization, shared modules, metrics), `CRITERIA.md` + `criteria.json`, `MARKET.md`, `slots.json` (registry of universes), `ideas/`, `scores/`, `audits/`, `metrics/`, `STATE.md`. |
| `platform/` | Local web platform: dashboard, decision engine and prompt generator (`web/`, `server/`, `shared/`, `clip-studio/`). |
| `devloop/` | PilotBlox, the desktop product. See [PilotBlox](#pilotblox). |
| `scripts/` | PowerShell automation for Roblox: publish, metrics, game page, developer products, questionnaire, universe creation. |
| `tools/economy-sim/` | Economy simulator (Star Garden) used to lock pacing targets. |
| `tests/` | Lune test runner for the pure Luau modules of games 01-03 and the shared base. |
| `.claude/skills/` | Claude Code skills that drive the work: `/cycle`, `/idea-new`, `/idea-review`, `/toy-test`, `/launch`, `/devloop`. |
| `CLAUDE.md` | Operating rules for the agent working in this repository. |
| `build/` | Generated place files and clips (git-ignored). |

---

## The game portfolio

Each game occupies a **slot** in `portfolio/slots.json`. A slot holds the universe and place ids and a status: `empty`, `planned`, `building`, `private-test`, `live` or `dead`.

| Slot | Game | Status | Notes |
|---|---|---|---|
| `01-star-garden` | Star Garden | building | Shared base; economy simulator in `tools/economy-sim`. |
| `02-daily-tower` | Daily Tower | building | Shared base. |
| `03-rocket-yard` | Rocket Yard | building | Shared base. |
| `04-nonsenseauto` | Nonsenseauto | building | Imported, self-contained (own `CLAUDE.md`, tooling, `docs/PLANO.md`). |
| `05-hortigang` | HortiGang | live | Imported, self-contained, with its own test suites. |
| `06-bait-buddy` | Bait Buddy | live | Shared base; grew from its toy tests. |
| `07-anzol-orbital` | Anzol Orbital | live | Built end to end inside PilotBlox. |
| `08-critter-trail` | Critter Trail | live | Built end to end inside PilotBlox. |
| `09-empty` | n/a | empty | Reserved universe, to be recycled. |

Games 07 and 08 were made with PilotBlox and live in its projects folder, not in `games/`.

### Workflow skills

- **`/idea-new [n] [theme]`** proposes ideas, writes `portfolio/ideas/<id>.md` and gets blind scores.
- **`/idea-review <id>`** improves a weak idea on its lowest criteria and gets it rescored blind.
- **`/toy-test <id>`** builds the toy test in `toys/<id>/` and records the verdict in the idea file.
- **`/cycle`** runs one autonomous work cycle on a game: pick the most important task, implement it, validate, publish a saved version and record the state.
- **`/launch <nn-name>`** prepares the game page (name, description, translations, icon, thumbnails, developer products, maturity questionnaire). It stops before going public.

---

## PilotBlox

A desktop app that lets Roblox creators run the same loop on their own games: pick an idea, build, publish, read metrics and evolve. It is sold by subscription.

```
App (Tauri 2)                               Server (api.pilotblox.com)
┌──────────────────────────────┐           ┌──────────────────────────────┐
│ React UI                     │  HTTPS /  │ Accounts, billing, licenses  │
│ Rust core                    │◄─────────►│ Agent loop (Claude API)      │
│  - tool executor             │ WebSocket │  - prompts, skills, rules    │
│  - Roblox Open Cloud         │           │  - criteria and market data  │
│  - rojo / lune / selene      │           │ Credits and usage metering   │
│  - OS credential vault       │           │ Game telemetry ingest        │
│  - Studio bridge (MCP)       │           │ Update feed and installers   │
└──────────────────────────────┘           └──────────────────────────────┘
```

**How a session runs.** The app opens a session on the server, which runs the Claude agent loop with *remote tools* (read and edit files, build, test, publish). Each tool call travels over the WebSocket, and the Rust core executes it in the project folder on the creator's machine and returns the result. The creator's Roblox Open Cloud key stays in the OS vault and never reaches the server. The game's code and universe always belong to the creator.

### Layout of `devloop/`

| Path | What it is |
|---|---|
| `app/` | Tauri 2 desktop app: React + Tailwind UI (`src/`), Rust shell (`src-tauri/`). |
| `core/pilotblox-core` | Project files, tool executor, Roblox Open Cloud, local toolchain. |
| `core/pilotblox-bridge` | WebSocket link to the server; runs remote tools in the project folder. |
| `core/pilotblox-projects` | Create, open and list projects, with an embedded local git history. |
| `core/pilotblox-roblox` | The creator's Open Cloud key in the system vault, and Open Cloud actions. |
| `core/pilotblox-toolchain` | Roblox toolchain embedded as libraries: Rojo builds and Lune scripts. |
| `server/` | TypeScript server (Node, `tsx`): auth by e-mail code, sessions, agent loop, billing (Paddle), credits, licenses (Ed25519), telemetry, update feed. Postgres in production, PGlite in tests. Migrations in `server/migrations/`. |
| `site/` | Website (Vite + React + Tailwind) in four languages: product, pricing, sign-in, account, download. Hosted on Cloudflare Pages. |
| `tools/` | Release scripts (`release.ps1`, `publish-release.ps1`), notices, clip tooling. |
| `STATE.md` | Living task list and technical decisions. |

The full product plan is in `platform/DESKTOP.md`.

### Infrastructure

| Piece | Where |
|---|---|
| API server + Postgres | Railway, project `pilotblox`, domain `api.pilotblox.com` (`devloop/server/.railway/railway.ts`). |
| Website | Cloudflare Pages, project `pilotblox` (`pilotblox.com`, `www.pilotblox.com`). |
| E-mail (sign-in codes) | Resend, from `login@pilotblox.com`. |
| Payments | Paddle (sandbox for now). |
| Installers and updates | Stored by the server and served from `/downloads/...`, signed with the Tauri updater key. |

---

## Getting started

### Requirements

- Windows 10/11 (the scripts are PowerShell; the app is released for Windows first).
- [Rokit](https://github.com/rojo-rbx/rokit), which installs the Roblox toolchain pinned in `rokit.toml`: Rojo, Lune, Selene, StyLua and rbxcloud.
- Node.js 22+ and npm.
- Rust (stable) with Cargo, for PilotBlox.
- Roblox Studio, for live testing.

### Setup

```powershell
git clone git@github.com:vitor-92/autogaming.git
cd autogaming

# Roblox toolchain
rokit install

# Node dependencies
cd platform;       npm ci; cd ..
cd devloop/server; npm ci; cd ../..
cd devloop/site;   npm ci; cd ../..
cd devloop/app;    npm ci; cd ../..

# Rust core (also needed by some server tests)
cd devloop; cargo build --workspace; cd ..

# Secrets
copy NUL .env   # then fill it in, see "Configuration and secrets"
```

### Check that everything works

```powershell
selene games shared                 # lint
lune run tests/run                  # Luau tests (games 01-03 + shared base)
rojo build games/06-bait-buddy -o build/06-bait-buddy.rbxl
cd platform;       npm test; npx tsc --noEmit; cd ..
cd devloop/server; npm test; npx tsc --noEmit; cd ../..
```

---

## Common commands

### Games

| Task | Command |
|---|---|
| Build a game | `rojo build games/<nn-name> -o build/<nn-name>.rbxl` |
| Live sync to Studio | `rojo serve games/<nn-name>` (each slot has its own `servePort`; test in an empty Baseplate) |
| Lint / format | `selene games shared` / `stylua games shared tests` |
| Tests | `lune run tests/run` |
| HortiGang tests | from `games/05-hortigang`: `lune run tests/run`, `lune run tests/server/scenarios`, `lune run tests/syntax` |
| Economy sim | `lune run tools/economy-sim/stargarden [minutes]` |
| Toy test | `rojo build toys/<id> -o build/toy-<id>.rbxl`, `lune run toys/<id>/run.spec` |
| Publish (saved) | `./scripts/publish.ps1 <nn-name> -VersionType saved` |
| Publish (live) | `./scripts/publish.ps1 <nn-name> -VersionType published` (needs the owner's confirmation) |
| Metrics | `./scripts/metrics.ps1 <nn-name> [-Days N]` |
| Game page | `./scripts/game-page.ps1 <nn-name> [-Public] [-SkipImages]` |
| Developer products | `./scripts/create-products.ps1 <nn-name>` |
| Maturity questionnaire | `./scripts/questionnaire.ps1 <nn-name> fetch\|preview\|submit` |

### Platform

```powershell
cd platform
npm run dev        # web on http://127.0.0.1:5310, API on 4310 (localhost only)
npm test
npm run snapshot   # save metric history of games with players
```

### PilotBlox

```powershell
# Server
cd devloop/server
npm run dev        # tsx watch
npm test           # vitest (needs `cargo build --workspace` in devloop/ first)

# Website
cd devloop/site
npm run dev
npm run build      # output in dist/, deployed with `wrangler pages deploy`

# Desktop app
cd devloop/app
npx tauri dev

# Release (from devloop/): bump version, build installers, commit + tag, publish to the update feed
./tools/release.ps1 [-Bump patch|minor|major] [-NoPublish] [-Mandatory]
```

---

## Configuration and secrets

Secrets live in a `.env` file at the repository root, which is git-ignored. Never commit it.

| Variable | Used for |
|---|---|
| `ROBLOX_API_KEY` | Open Cloud: publishing, metrics (DataStore), developer products, images. |
| `ROBLOX_COOKIE` | Only for the few Creator Hub steps Open Cloud does not offer: creating universes, game page text and visibility, the maturity questionnaire. |
| `ANTHROPIC_API_KEY` | Local agent runs and evals of the PilotBlox server. |
| `OPENAI_API_KEY` | Image generation. |
| `RESEND_API_KEY` | Sign-in e-mails. |
| `PADDLE_SANDBOX_API_KEY`, `PADDLE_API_KEY` | Billing. |
| `CLOUDFLARE_API_TOKEN`, `CLOUDFLARE_ACCOUNT_ID`, `CLOUDFLARE_ZONE_ID` | Website deploys and DNS. |
| `PILOTBLOX_RELEASE_TOKEN` | Uploading installers to the update feed (same value as `DEVLOOP_RELEASE_TOKEN` on the server). |

The production server reads its own variables on Railway: `DATABASE_URL`, `AUTH_SECRET`, `DEVLOOP_*`, `PADDLE_*`, `RESEND_API_KEY` and others. `devloop/server/src/config.ts` and `devloop/server/src/index.ts` list them all.

The Tauri updater signing key is kept outside the repository, in `~/.devloop/updater.key`.

---

## Conventions

- **Games must be original.** Working inside a genre is fine; copying a specific game's name, characters, art or levels is not.
- **Language.** Game text is written in English, with Portuguese and Spanish before launch. The PilotBlox app and site ship in four languages. Most planning documents are in Portuguese.
- **DataStore names** carry the game key and a version (`<gameKey>_metrics_v1`), because a recycled slot keeps the old universe's data.
- **Telemetry.** Every game logs through `Telemetry`.
- **Build and lint pass before any publish.**
- **Human confirmation** is required for live publishing, spending Robux and making an experience public.
- **Living state.** `STATE.md` files (portfolio, each game, `devloop/`) hold the current focus, tasks, bugs and decisions. They are the source of truth.

---

## Documentation map

| Document | Topic |
|---|---|
| `CLAUDE.md` | Rules for the agent working in this repository. |
| `portfolio/PLAN.md` | Monetization rules, shared modules, metrics and build order. |
| `portfolio/CRITERIA.md` | How new projects are chosen (v3): criteria, gates, anchors, calibration. |
| `portfolio/BLIND_SCORING.md` | How ideas are scored blind. |
| `portfolio/MARKET.md` | Roblox market data, dated and sourced. |
| `portfolio/STATE.md` | Portfolio state. |
| `games/<nn-name>/PLAN.md`, `STATE.md` | Per-game design and state. |
| `platform/PLAN.md` | The management platform. |
| `platform/DESKTOP.md` | The PilotBlox product plan. |
| `devloop/STATE.md` | PilotBlox task list and technical decisions. |
