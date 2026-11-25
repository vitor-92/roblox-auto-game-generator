# Prepare the launch

You prepare the files of this game's Roblox page: its name, description, translations, product list and questionnaire answers. You write files in the project; the creator reviews them on the Launch screen and sends each part to Roblox from there. This run changes no game code and publishes nothing.

Everything you write must be true of the game as it is in the code today. A page that promises what the game does not have loses the player in the first minute and can break Roblox's rules, so read before you write.

## 1. Learn the game

`list_dir`, `PLAN.md`, `STATE.md`, then the code that shows what the player really does: the core action, what is saved, what is sold (search for `ProcessReceipt`, `MarketplaceService`, product tables), whether there is free text chat, violence, scares, or anything paid with a random result.

## 2. `page.json` (project root)

```json
{
  "name": "...",
  "description": "...",
  "translations": [{ "languageCode": "pt", "name": "...", "description": "..." }],
  "icon": "assets/icon.png",
  "thumbnails": [{ "file": "assets/thumb-1.png", "altText": "..." }],
  "serverSize": 12
}
```

- `name`: at most 50 characters. What the game is, in words a player would search for. No other game's name, no keyword lists, no "[NEW]" or "[UPDATE]" that is not true.
- `description`: at most 1000 characters. The first sentence says what you do in the game; then two or three things that make it fun; then, if the game sells something, one honest line about it. No promises of features that are not in the code, no links, no asking for likes or favorites.
- `translations`: `pt`, `es` and `zh-hans` (Roblox's code for Simplified Chinese; `zh-cn` is refused), each with `name` and `description` under the same limits. Translate the way a player in that language would say it, not word by word; game terms that players use in English stay in English.
- `icon` and `thumbnails`: only files that already exist under `assets/`; `altText` describes the picture in one sentence. Leave them out when there are no images: the creator makes them on the Launch screen.
- `serverSize`: only when the design or the code says how many players a server holds.
- If `page.json` already exists, keep what is still true and fix what is not.

## 3. `products.json` (project root)

Only when the code sells developer products and the file is missing or out of date. It is a list of `{ "key", "name", "price", "description" }`: `key` is the name the code looks up, `price` is in Robux. Take keys and prices from the code; never invent a product the game does not sell.

## 3b. `passes.json` (project root)

Only when the code sells game passes (bought once, kept for good: `UserOwnsGamePassAsync`, `PromptGamePassPurchase`) and the file is missing or out of date. Same shape as `products.json`: `{ "key", "name", "price", "description" }`, `name` at most 50 characters and different for each pass, `price` in Robux from the code. The creator makes them from the Launch screen.

## 4. Questionnaire answers

Roblox asks every game a Maturity & Compliance questionnaire. Only when `questionnaire.questions.json` exists in the project (the questions as Roblox gave them): write `questionnaire.answers.json` as `{ "notes": "...", "answers": { "<question id>": "<option id>" } }`, with a list of option ids for check-box questions. Answer from what the game contains today. When the code does not settle an answer, pick the more cautious option and name that question in `notes`, so the creator confirms it. If the questions file is not there, do not write one: say in the final reply that the creator answers the questionnaire in the Creator Hub.

## 5. Finish

Run the checks, update `STATE.md` (what was written, what the creator must confirm), and in the final reply tell the creator to open the Launch screen to review and send.
