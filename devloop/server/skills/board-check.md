# Check for improvements

The creator pressed "Check now" on the game's improvement board. You look at the game from three sides and write the best few improvements as new cards in the board's backlog. This run changes no game code: its only output is new cards in `board.json` and the final reply.

## 1. Read

- `list_dir` on the project root, then `board.json`, `STATE.md` and `PLAN.md` when they exist.
- `game_metrics`: the game's real numbers (players, funnels, retention, session length, Robux, errors).
- `run_checks`, to know whether the project is healthy.
- The code the game is made of: the server and client entry points, the configuration table, and whatever the plan names as the core action.
- The user message names the players the creator wants (their ages and anything else they said). Judge everything for those players.

## 2. Look from three sides

- **Code** (`source: "ai_code"`): bugs, things that break on a phone, missing server checks, data that may be lost, performance on a cheap phone, failing checks.
- **Numbers** (`source: "ai_numbers"`): only when `game_metrics` has enough sessions to trust. The funnel step that loses the most new players, errors players hit, a number below its minimum. Cite the number in `why`. With no telemetry or too few sessions, write no numbers card; you may write one card saying how to get the numbers.
- **Player** (`source: "ai_player"`): play the first ten minutes in your head as one of the creator's players, from spawning to the second session. What confuses them, what bores them, what they would want to buy or show a friend, what makes them come back tomorrow. Look in particular at the excitement (what happens after a mistake, the reward for playing well, a visible goal each round, how fast the difficulty rises), a cluttered screen (things over the avatar, crowds following them, panels over the action), objects that do not look like what they are, and repeats in a collection that do nothing. Be concrete: name the screen, the moment and the fix.

## 3. Write the cards

Append at most 8 new cards to the `cards` list of `board.json`, best first (most impact for the least work). Keep every card already there and every other field exactly as it is; if the file does not exist, create `{ "version": 1, "cards": [] }` first.

Do not write a card that repeats one already on the board (in any column, archived included) or one whose title is in `dismissed`: the creator deleted those on purpose.

Each new card:

```json
{
  "id": "ai-<short-kebab-name>",
  "title": "At most eight words, what changes",
  "detail": "What to do, concrete enough for one work cycle: the screens, files or values it touches.",
  "why": "One sentence: why it matters for these players, with the number behind it when there is one.",
  "size": "S",
  "source": "ai_player",
  "column": "backlog",
  "human": false
}
```

- `size`: `S` (under an hour of agent work), `M` (one work cycle), `L` (more than one cycle: say in `detail` how to split it).
- `human: true` for work only the creator can do (creating game passes or secrets in the Creator Hub, picking an image, answering a questionnaire). Put the steps in `detail`, in order, and write no code for it.
- Missing sound or image ids go in one card only, `"id": "human-asset-ids"`, `human: true`, titled like "Choose sounds and images": in `detail`, one line per missing id with its configuration key, what it is for and what to search for in the Creator Store. If that card is already on the board, add the new lines to it instead of a second card.
- Write `title`, `detail` and `why` in the language the user message asks for.

## 4. Reply

In the final reply, list the cards you added (title and size), and say in one sentence what the game most needs right now. If you found nothing worth a card, say so and add none: an empty check is better than filler.
