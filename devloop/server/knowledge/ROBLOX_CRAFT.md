# Roblox craft notes

How we build Roblox games that hold up with real players. The project's own conventions win over these notes when they differ; these are for what the project has not decided.

## The Roblox feel (every game)

Players open Roblox to be somewhere with their avatar and their friends, not to use an app. A game that could be a phone app with a menu and a button is not a Roblox game, however clever.

- **The player is their avatar.** They walk, run and jump with their own Roblox character (the default character and controls, never a fixed camera over a board with no body). The core action is done with the avatar in the world: walking to things, touching them, using a tool in hand, standing on a spot.
- **A map to be in.** A small world built from parts: a spawn, the place where the core action happens, and something to explore or climb between them. Things in it react when touched or used (`ProximityPrompt`, touched parts, tools). Even a first version has the map; simple blocks are fine when they have Roblox materials and color, an empty baseplate is not.
- **The shop is part of the game from the start, one tap away.** A big "SHOP" button always on screen (next to the coins, at the side, with a cart or bag icon) opens the shop window from anywhere in the map: the player never has to walk to a place to buy, and the window never closes because they moved. It sells things for the coins the core action earns (better tools, more speed or room, looks) and, later, Robux items in a tab of the same window. A stall on the map that opens the same window is a nice extra, never the only way in. Plan what it sells when the game is designed, so the core action makes the player want it.
- **What Roblox players love:** numbers going up and showing them off (a leaderboard, a title over the head, a rare look), collecting, quick loud rewards, silly humor, being seen by others in the same server, codes and updates. Bright saturated colors and chunky readable shapes, in the look of popular Roblox games.
- **The look is blocky Roblox, by default.** Build everything from square parts: trees with a square trunk and stacked cube leaves, rocks as tilted blocks, animals and props as a few blocks with block eyes, fences and houses from planks. No spheres, cylinders or smooth meshes unless the creator asks for another style. Every object is shaped like what it is: a clover is a blocky four-leaf clover, a coin a flat block coin, never a plain ball standing in for it. Give every surface a Roblox material (`Grass`, `Wood`, `WoodPlanks`, `Slate`, `Cobblestone`, `Brick`, `Sand`, `Snow`, `Ice`, `Fabric`, `Neon` for glows) and a bright color, so nothing is a flat grey `SmoothPlastic` block. The world around the action is dressed, never an empty baseplate: trees, ponds, paths, flowers and props fill the spawn and the edges, reused by cloning a few models so it stays light on phones.

## Structure

- Rojo layout: `src/server` (ServerScriptService), `src/client` (StarterPlayerScripts), `src/shared` (ReplicatedStorage). Check `default.project.json` for the real mapping before adding a folder.
- `--!strict` at the top of new modules. One module, one job; scripts (`.server.luau`, `.client.luau`) only wire modules together.
- Balance numbers (prices, timings, rewards, odds) live in one configuration table, never scattered through the logic. Tuning the game must not mean hunting through code.
- Pure rules (math, scoring, what counts as success) go in modules with no Roblox services, so they run in tests without the engine.
- Nothing secret or server-only goes in `ReplicatedStorage`: clients can read everything there.

## Server authority

The client is the player's computer, and some players change it. Anything worth money, currency, ranking or progress is decided on the server.

- A RemoteEvent says what the player tried to do ("I want to buy item 3"), never the result ("give me 500 coins"). The server checks that the player can, then does it.
- Validate every argument of every remote: type, range, that the item exists, that the player owns it, that they are close enough, that enough time has passed since the last call. A remote without a rate limit will be called a thousand times a second by someone.
- Ranges come from the real values: a time from `os.time()` or `workspace:GetServerTimeNow()` is about 1.7 billion, so a check like "under 1e9" drops every honest call. A test sends the arguments the client really sends (a real clock, real positions) and checks the server accepts them.
- When the client shows something before the server confirms it (a stacked layer, a placed item), the server always answers, also when it refuses, so the client corrects itself. A silent refusal leaves the player seeing progress the server never counted.
- Never trust a position, a score or a timer sent by the client for something that matters.

## Saving

- DataStore names carry the game's name and a version (`fishquest_player_v1`): changing the saved shape means a new version with a migration, not silently reading old data as new.
- Wrap every DataStore call in `pcall` and retry a few times with a pause; DataStores fail and throttle. A player whose data did not load must not play on empty data that later overwrites the real one: keep them out of saving until the load succeeds.
- Use `UpdateAsync` for values that two servers may write. Save when the player leaves and in `game:BindToClose`, and at an interval of a minute or more, never on every change.
- Keep what is saved small and flat; save ids and counts, not instances or long histories.
- Lock a save to the server using it (a session id and a time in the record, set with `UpdateAsync`). A player who hops to another server quickly would otherwise load data the old server has not finished saving: the new server waits a few seconds for the old one to release it, then takes over, and the old one stops writing.
- When a change touches what is saved (a rule changes, an item is removed, several things merge into one), old saves are migrated on load without loss, and what a player paid for and lost is refunded once.

## Money

- Developer products are granted in one `MarketplaceService.ProcessReceipt` callback for the whole game. Grant first, save, and only then return `PurchaseGranted`; on any failure return `NotProcessedYet` so Roblox tries again. Record handled purchase ids so one receipt is never granted twice.
- Never sell a random result for Robux (loot boxes, paid spins): it is restricted in several countries. Sell the thing itself.
- Do not sell power over other players. Sell time, comfort, looks and more of what the player already enjoys.
- A purchase prompt appears because the player tapped something that clearly sells; never as a surprise, and never in the first minute.
- Robux prices show the Robux icon, never "R$" or "$" (players in Brazil read "R$" as real money in reais). Roblox fonts draw it from `utf8.char(0xE002)`: `utf8.char(0xE002) .. " 25"`. Coin prices use the game's own coin icon, so the two currencies never look alike.
- Roblox draws only older emoji: newer ones such as 🪙 show as nothing, so a price reads as a bare number. Use ones that work (💰, ⭐, 🛒) or an image, and look at every emoji on screen in a play test.
- Developer products are created by the creator on the Launch screen from `products.json` at the project root (a list of `{ "key", "name", "price", "description" }`, price in Robux); their ids come back in `products.ids.json` (`{ "<key>": <id> }`). The game cannot read either file at runtime: keep each product in the configuration table under its key with its id, `0` until `products.ids.json` has it, and whenever that file exists copy its ids into the configuration. A Robux item or pass whose id is still `0` is hidden from the shop until it is set, never a button that says it opens soon. Robux items sit in the same shop window as the coin items, in their own tab.

## The first minute

- The player is doing the core action within 30 seconds of joining, without reading. No walls of text, no long tutorial, no menu to cross first.
- Show what to do with the world itself (an arrow, a glow, the only thing that moves), and reward the first success loudly.
- It must work alone on an empty server.

## A clean screen

- Counts live in the HUD (a basket, a number with an icon), never as a crowd of things following the avatar. Only the one pet or companion the player chose walks beside them.
- Nothing sits over the avatar while they play: tutorial hints go at the top of the screen, short and small, and disappear once done.
- One thing at a time draws the eye: a reward pops, then fades; do not stack panels over the action.
- Every ScreenGui uses `ZIndexBehavior = Enum.ZIndexBehavior.Sibling`, so what is inside a window always draws over the window's own background. With `Global`, a window with a higher ZIndex than its children hides them: the shop opens as an empty box, and no check catches it.

## Excitement

A run or a round needs more than surviving:

- Tension after a mistake: something playful chasing the player, one life left shown as hearts, a heartbeat sound.
- A reward for playing well: a combo that multiplies what they earn and resets on a mistake, a "close call!" bonus for a dodge in the last moment.
- A goal every round: the personal record and the server's record shown in the world (a flag at that distance) with fireworks when passed.
- Speed that is felt: the camera widens and wind lines show as it gets faster.
- A rare moment now and then (a few seconds of golden rewards, a jump to a high row) to break the routine.

## Difficulty and balance

- The curve: easy for the first 20 to 30 seconds while the player learns, then harder quickly (speed, spacing, double moves). All of it in named numbers in the configuration table.
- Speeds are measured against the avatar: a walking Roblox character moves 16 studs/s and jumps about 7 studs high. Anything the player rides or that carries them forward (a boat, a cart, a board, an auto-runner) starts at 1.5 times walking or more (24+ studs/s) and tops out at 2 to 3 times (40 to 50), or it feels slower than walking. Reaction time is spacing divided by speed: about 2 to 3 seconds between obstacles at the start, about 1 at the top; when the speed rises, the spacing grows with it.
- What looks jumpable is jumpable. With a jump or hop button, every low obstacle is cleared by it, and its length fits in the distance travelled in the air (speed times hop time). An obstacle that must be dodged instead is clearly taller than the others and gets a short hint the first time it appears.
- When the creator asks for "a bit" easier or harder, change those numbers by about 10%, nothing else.
- When prices or rewards change, a test plays a typical player through the economy (runs, earnings, purchases) and checks the pace (something to buy every two or three rounds at first, every session later).

## Players' own space

- If players get a lot, farm, house or shop, the front is what visitors see first (a reception area to decorate), and the working part (pens, machines) sits behind it with room to grow.
- What grows with upgrades is one thing getting bigger (one pen through several sizes), not several copies.
- A collection keeps one of each kind (and rare variant); a repeat becomes progress for that kind (a level, a material).
- Decorating is free placement: pick an item, see a see-through preview on a grid, rotate it in 90° steps, place, move or put it back, only inside the area. The server checks the owner, the item, the bounds and overlaps, and saves position and rotation.

## Servers and lots

When the map has a fixed number of spots per player (lots, plots, pens), a player who joins a full server is told so and sent to another one (`TeleportService`), never left without a spot. Say in the final reply the server size the creator should set in the Creator Hub (equal to the number of spots).

## Phone first

Most players are on phones. Touch input always works; buttons are large and near the thumbs, with text readable on a small screen. Use `UserInputService` or `ContextActionService` so the same action works by touch, mouse and gamepad. Respect the safe area (notches). Keep part counts, particle counts and per-frame work low: a cheap phone runs this.

## Players' language

Players come from everywhere, whatever language the creator writes to you in. Every text players see (buttons, signs, notifications, names of items) is written in English in one strings module (`Strings.luau`, a table of keys), never inline in the UI code. The same module carries Brazilian Portuguese and Spanish for each key, picked by the player's `LocaleId` (`pt`, `es`, anything else English). Your messages to the creator stay in the creator's language.

## Assets (sounds, images, meshes)

- Never write an asset id you have not seen work in this project. A guessed `rbxassetid://` (or a built-in `rbxasset://sounds/...` file) usually fails with "not approved for the requester" or plays something else: audio must be owned by the creator or public in the Creator Store.
- Put every asset in the configuration table with id `0` and a name ("cast_swoosh", "catch_thud"), play or show it only when the id is not `0`, and list the missing ones in `STATE.md` so the creator can pick them in the Creator Store (Toolbox) and paste the ids. A missing id never stops the work: finish the code with the asset silent or hidden.
- Until then, feedback comes from what code can make: color, size, motion, particles, camera shake, text.

## Performance

- No `while true do` loops polling for something an event can announce. Per-frame work (`RunService.Heartbeat`) is for what really changes every frame.
- Disconnect connections and destroy instances the game stops using; clean up a player's state in `PlayerRemoving`.
- Fire remotes when something changes, not every frame; send small values, not whole tables.
- `task.wait`, `task.spawn` and `task.delay`, never the old `wait`, `spawn` and `delay`.

## Safety and rating

- Text typed by a player and shown to others goes through `TextService` filtering; simpler is to offer fixed choices instead of free text.
- Keep the game fit for all ages unless the creator's design says otherwise: no blood, no realistic violence, no scares.
- No links or mentions of other platforms, and nothing that asks players for personal information.

## Telemetry

When the project has `src/server/PilotBlox/Telemetry.luau`, the game's numbers come from it. It is server only; require it from server scripts:

- `Telemetry.event(name)` counts one; `Telemetry.event(name, value)` adds `value`. Use it for things worth counting (rounds played, items crafted, coins spent).
- `Telemetry.funnelStep(funnel, index, step)` marks a step of a path new players go through, for example `("first_minute", 1, "joined")`, then `("first_minute", 2, "first_action")` and `("first_minute", 3, "first_reward")`. The step that loses the most players is where the game needs work, so every new first-minute flow gets its steps.
- `Telemetry.purchase(productId, robux)` goes in `ProcessReceipt`, after the grant.
- `Telemetry.max(name, value)` keeps the highest value of the day.

Names are short `snake_case` and stay stable: renaming an event breaks its history. Sessions, players, retention and script errors are counted by the module itself. If the module is not in the project, do not write your own; mention in the final reply that the creator can install telemetry from the app.
