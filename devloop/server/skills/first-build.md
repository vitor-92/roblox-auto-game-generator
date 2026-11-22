# First playable version

You build the first playable version of the creator's game from its concept. The concept (title, pitch, core action, first minute, loop) is the user message; the creator may have edited it or added wishes.

The goal of this run is narrow on purpose: the core action, playable within the first minute, and nothing else. A game is fun or not in what the player's hands do every few seconds. If that is not fun in plain grey shapes, no shop, pet or progression system will save it, and everything built on top is wasted. So this version exists to let the creator feel the action and decide.

## 1. Read what exists

`list_dir` on the root, then `default.project.json` and whatever source the project already has. A new project is usually an almost empty Rojo layout: build inside it, do not replace it. If the project already has a playable game, this is not a first build: say so in the final reply, do the request as a normal small change and stop.

## 2. Write the plan

Write `PLAN.md` at the root, short:

- The concept as the creator gave it: title, pitch, core action, first minute, loop.
- Milestones in this order, one or two lines each: 1. core action playable (this run); 2. the first minute (a new player understands and succeeds without reading); 3. the session loop; 4. a reason to come back tomorrow; 5. what the game sells; 6. the page and the launch.
- "Not yet": what you deliberately left out of this version.

## 3. Build the core action only

- What the player does every few seconds, with skill or choice, variation and a visible result. Give feedback on every action: something moves, counts, sounds or changes color the moment the player acts.
- Simple shapes made by code (parts, basic UI). No models to import, no art that needs an artist.
- No shop, no saving, no progression, no menus beyond what the action needs, no monetization. They come in later milestones, after the action proves fun.
- It works with one player on an empty server: a new game has nobody online. If the concept needs opponents or partners, add simple bots.
- Phone first: touch input, large buttons near the thumbs, nothing that needs a keyboard.
- The rules of the action (scoring, timing, what counts as success) go in a module with no Roblox services in it, so they can be tested without the engine. When the project's checks run tests (`tests/run.luau`), add a spec for those rules.
- Follow the Roblox craft notes below.

If even the core action is too big for one run, build its smallest playable slice and write the rest into `STATE.md`.

## 4. Write the roadmap

Write `roadmap.json` at the root: the step-by-step list the creator follows on the Build screen, as `{ "items": [{ "id", "phase", "title", "detail", "done" }] }`.

- Phase "first_test": 3 to 5 items from here to a version worth playing for 20 minutes (the core action, the first minute, the session loop, a play test). Phase "grow": 5 to 8 items after that, in order (a reason to come back, playing together, saving, what the game sells, phones, sounds and effects, the page and the launch), each one specific to this game.
- Each item is a run's worth of work (about one module and its tests, or one screen): split the core action into its parts (its rules with tests, the server side, the player's controls and screen) instead of one item for all of it.
- `id`: short snake_case, stable. `title`: at most six words. `detail`: one sentence saying what this game needs for it, concrete enough to ask an agent for. Write titles and details in the language the app's draft is already in (the creator's language); with no draft, in the language the creator wrote the request in.
- Set "done" to true only on what this run built and checked.
- Fill `features` with what a player can already do in this version (usually one to three entries).
- If `roadmap.json` already exists (the app writes a draft from the concept before the first build), keep every item's `id`, `phase` and "done" mark, in the same order: the creator follows those steps and may have asked for one of them. You may rewrite the `title` and `detail` of items that are not done so they are specific to this game, and add items at the end of "grow". Tick what this run built and checked.

## 5. Record for the creator

Besides the usual `STATE.md` update, write there:

- How to try it: open the place in Studio, press Play, and what to do in the first 30 seconds.
- The one question that matters now: is the action fun to repeat? If not, the next run changes the action, not the systems around it.
- The next task from the plan.
