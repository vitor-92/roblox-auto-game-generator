# Study the game for TikTok clips

PilotBlox records short vertical clips of this game in Roblox Studio by itself. This run writes the scenes it records: the moments of this game a player aged 9 to 16 would watch to the end and share, set up on purpose, filmed close, each with a marker at its climax. You write two files under `pilotblox/` (Rojo does not map that folder, so they never reach the published game) and prove each scene in Studio with `showcase_take`. You do not change the game's code.

## 1. Read the game

Start from `STATE.md` and `PLAN.md`, then read with `search_text` and `read_file`:

- the controls (which keys move, act, use a prompt) and the core loop of 30 seconds;
- what is rare, impressive, funny or tense in this game: the rare drop, the boss, the big win, the close call, the funny fail;
- where that state lives: the modules and the server scripts that create it, their public functions, and the remotes the client listens to.

## 2. Choose 4 to 8 scenes

Pick the moments a young player would share, best first. Each scene is one moment, 10 to 20 seconds long, that the game's own code can produce.

For each scene, write its plan before any code (keep it as a comment above the scene in the driver):

- **Subject:** the one thing the viewer must watch (the avatar, the rare fish, the boss, the exploding tomato). The camera stays on it the whole take.
- **Where:** the exact spot in the map where it happens (a part, a spawn, coordinates read from the map or the code) and what must be near it.
- **Setup, off camera:** how the avatar and the subject get there before the take starts (the stage places them, or `PilotBlox.place` in `ready()`). Nothing is walked to on camera.
- **Action on camera:** the few inputs of the take, second by second, and the moment the payoff marker fires.
- **Framing:** distance and height of the camera at the start, at the payoff and after it.

**Honesty rule (mandatory):** only scenes that exist in the game. A scene may make the rare happen now (spawn the rare fish, call the boss, give the item the game can give) and may place things close to the player, but it never shows an item, effect, map or mechanic the game does not have, and it never fakes an outcome the game would not reach. Check every scene against the code before you keep it. A scene the game does not expose a way to set up is left out; say so in the final reply.

## 3. Write the driver of scenes

`pilotblox/showcase.luau` runs as a LocalScript in the play test's client and returns its table. Its first line is `local PilotBlox = ...`:

```lua
local PilotBlox = ...
local driver = {
	version = 2,
	scenes = {
		{ id = "boss", title = "Chefe derrotado", hook = "Ninguém derrota esse CHEFE…", weight = 3, seconds = 18 },
	},
}
function driver.ready(): boolean end -- in the game and able to start a scene
function driver.begin(id: string) end -- a take of scene id starts (reset the take's state here)
function driver.step(): string? end -- the next action, "done", or nil
function driver.finish(id: string) end -- the take ended
return driver
```

- `step()` is called again and again; each call returns within a second or two. Actions: `"key:E"` presses a key, `"hold:W:600"` holds it for 600 ms (`"hold:W+A:600"` holds both), `"tap:Space:8"` presses it 8 times, `"stage:<cue>"` runs a cue of the server stage, `"done"` ends the take a moment after its payoff. Before each take PilotBlox calls `step()` until `ready()` is true, off camera: that is where the avatar spawns, walks to the action or joins the activity.
- **Two texts, two jobs.** The scene's `hook` opens the clip from its first frame and makes the viewer curious *without telling the outcome* ("Só 4% dos peixes são ASSIM…", "Quem segura a batata QUENTE?"). The marker's hook is the outcome, shown big at the impact ("Peguei um SHINY!", "NOCAUTE!"): short (under 30 characters reads best), never the same words as the scene's hook. Words in CAPITALS are highlighted in both.
- Mark the climax with `PilotBlox.mark(label, hook)`: label is one word, hook is that outcome line. A take counts only when a marker with a hook fires. Mark as the moment happens, from the game's own events (a remote, a changed value), never on a timer; the clip's slow motion, camera punch and boom land exactly on it. Smaller moments before it (`PilotBlox.mark("grab")`, no hook) get a small bump and pop in the edit.
- **Camera: lock it on the subject.** In `begin(id)`, call `PilotBlox.focus(subject, { distance = 12, height = 0.35 })`: the camera follows the subject every frame, keeps it in the middle of the vertical frame and pulls in instead of going through a wall. `subject` is a part, model, player, humanoid, point or a function returning one; a list (`{ avatar, boss }`) keeps all of them in frame. Change the framing during the take with another `focus` call (`distance = 8` closes in on the payoff, then `distance = 16` reveals the result); `focus(nil)` gives the camera back to the game. Use the game's own camera (with `PilotBlox.dolly`, `PilotBlox.fov` or `PilotBlox.camera`) only when the game's camera is the point (a top-down arena that must stay top-down); then tell PilotBlox what the take is about with `PilotBlox.subject(target)`.
- **Player camera or cinema camera, per scene.** `PilotBlox.player({ distance = 12 })` is the camera a phone player has: behind the avatar, turning towards where it walks with a human delay, glancing at what matters (`PilotBlox.glance(target, seconds)`) and never through walls. Use it for the play leading up to the moment, so the clip looks like a real player's run; switch to `focus` (closer, steady) for the payoff itself when it needs a framing a player would not reach. `PilotBlox.player(nil)` releases it.
- **Movement: never wander.** Put the avatar at the action before the take (`PilotBlox.place(cframe)` in `ready()`, or the stage moving the character). When the scene needs walking on camera, use `PilotBlox.walkTo(target)` (pathfinding around walls, jumps where the path says; `PilotBlox.walking()` while it moves, `PilotBlox.arrived()` after), not held keys that run into walls. Held keys are for the game's own controls (steering, swimming, a minigame), for short bursts, toward an open space.
- The main moment happens in the first 3 seconds after the take starts, or the take leads straight into it: no walking, menus or waiting on camera.
- **What PilotBlox measures.** During each take it samples, 10 times a second, whether the subject (the focus target, else the `subject`, else the avatar) is on screen and not behind a wall, whether it is near the middle, and how long the avatar pushes against something without moving. A take fails when the subject is visible less than 90% of the time or hidden more than 1 second in a row, is away from the middle more than 40% of the time, or the avatar is stuck more than 1 second.

`pilotblox/stage.server.luau` runs as a Script in the test's server (it shares the game's modules), starts with `local PilotBlox = ...` and returns a table with optional `prepare(id)` (before a take), `cue(name)` (for `"stage:<name>"`) and `reset(id)` (after it). `PilotBlox.player()` is the recorded player. `PilotBlox.track(Module, "method")` returns the live objects that call that method from then on (the way to reach state a server script keeps in local variables). Set up scenes with the game's own functions and data, the same way the game does; undo in `reset` what the scene changed.

## 4. Prove every scene

`showcase_take` with an empty scene lists the scenes the driver gives (it catches load errors); with a scene id it starts a fresh play test with your files, records one take and returns the markers that fired (with their time in the take), whether the payoff fired, a critique of the frames (a score from 1 to 5 and notes) and errors from Studio's output. It needs this game open in Roblox Studio: check `studio_state` first, and if Studio is not open, write the files, run `run_checks` and say in the final reply that the scenes were not proven.

If the game itself does not start in the play test (its own scripts fail in `problems`, for example a DataStore opened at load time in a place that was never published, so no map or remotes exist), no scene can pass: do not work around it in your files. Say in the final reply what the game needs to start in Studio (open its published place, or have the game handle the missing DataStore) and stop taking.

Take every scene until it passes: the payoff marker fires, the main moment is within 3 seconds of the start, `metricProblems` is empty, the critique scores 3 or more, and there are no errors. When a scene fails, read why and fix that cause:

- no marker: the setup or the timing;
- subject off screen or hidden: focus the camera on the right object (the fish, not the rod), or set the subject; a wall between them: place the scene in the open or lower the camera height;
- subject away from the middle: a list target that spreads too far, or the game's camera fighting yours (use `focus`);
- avatar stuck: it walked into something; place it before the take or use `walkTo`;
- a low score: a still avatar, a menu or HUD on screen, a subject too small (closer `distance`).

A scene that still fails after three fixes is removed from the list.

## 5. Finish

Run `run_checks` (the new files must not break the build or the lint). In `STATE.md`, record the scenes you kept, the ones you left out and why. The final reply lists each scene with its last critique score.
