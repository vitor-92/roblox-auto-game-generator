// Demo answers for the code screen: a small game with one changed file and one new image.

const ORDER_BOARD_BEFORE = `--!strict
-- The board above the counter: the orders waiting, oldest first.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

local OrderBoard = {}

local board: Frame? = nil

local function row(order: Config.Order): TextLabel
\tlocal label = Instance.new("TextLabel")
\tlabel.Size = UDim2.new(1, 0, 0, 32)
\tlabel.Text = string.format("%s  x%d", order.cake, order.amount)
\tlabel.TextScaled = true
\treturn label
end

function OrderBoard.show(orders: { Config.Order })
\tif not board then
\t\tboard = Players.LocalPlayer.PlayerGui:WaitForChild("Hud"):WaitForChild("Orders") :: Frame
\tend
\tfor _, child in board:GetChildren() do
\t\tif child:IsA("TextLabel") then
\t\t\tchild:Destroy()
\t\tend
\tend
\tfor index, order in orders do
\t\tlocal label = row(order)
\t\tlabel.LayoutOrder = index
\t\tlabel.Parent = board
\tend
end

return OrderBoard
`;

const ORDER_BOARD = ORDER_BOARD_BEFORE.replace(
  `\tlabel.Text = string.format("%s  x%d", order.cake, order.amount)
\tlabel.TextScaled = true
\treturn label`,
  `\tlabel.Text = string.format("%s  x%d", order.cake, order.amount)
\tlabel.TextScaled = true
\t-- Orders about to run out of time turn red, so phones can read them at a glance.
\tif order.secondsLeft <= Config.URGENT_SECONDS then
\t\tlabel.TextColor3 = Color3.fromRGB(230, 70, 70)
\tend
\treturn label`,
).replace(
  `\tfor index, order in orders do`,
  `\ttable.sort(orders, function(a, b)
\t\treturn a.secondsLeft < b.secondsLeft
\tend)
\tfor index, order in orders do`,
);

const CONFIG = `--!strict
-- Every number the bakery is balanced with.
export type Order = { cake: string, amount: number, secondsLeft: number }

return {
\tORDER_SECONDS = 45,
\tURGENT_SECONDS = 10,
\tSTREAK_REWARD = 50,
\tOVEN_PRICES = { 0, 250, 900, 2400 },
}
`;

const MAIN = `--!strict
local ServerScriptService = game:GetService("ServerScriptService")

local Orders = require(ServerScriptService.Server.Orders)
local Streak = require(ServerScriptService.Server.Streak)
local Telemetry = require(ServerScriptService.Server.PilotBlox.Telemetry)

Telemetry.start()
Orders.start()
Streak.start()
`;

const FILES: Record<string, string | null> = {
  "default.project.json": `{\n  "name": "pet-bakery-rush",\n  "tree": {\n    "$className": "DataModel",\n    "ReplicatedStorage": { "Shared": { "$path": "src/shared" } },\n    "ServerScriptService": { "Server": { "$path": "src/server" } },\n    "StarterPlayer": { "StarterPlayerScripts": { "Client": { "$path": "src/client" } } }\n  }\n}\n`,
  "page.json": `{\n  "name": "Pet Bakery Rush",\n  "description": "Run a bakery where pets do the baking.",\n  "icon": "assets/icon.png"\n}\n`,
  "README.md": "# Pet Bakery Rush\n\nRun a bakery where pets do the baking: serve orders against the clock with friends.\n",
  "selene.toml": 'std = "roblox"\n',
  "src/client/OrderBoard.luau": ORDER_BOARD,
  "src/client/Hud.client.luau": "--!strict\nlocal OrderBoard = require(script.Parent.OrderBoard)\n\nreturn OrderBoard\n",
  "src/server/Main.server.luau": MAIN,
  "src/server/Orders.luau": "--!strict\nlocal Orders = {}\n\nfunction Orders.start() end\n\nreturn Orders\n",
  "src/server/Streak.luau": "--!strict\nlocal Streak = {}\n\nfunction Streak.start() end\n\nreturn Streak\n",
  "src/server/PilotBlox/Telemetry.luau": "--!strict\nlocal Telemetry = {}\n\nfunction Telemetry.start() end\n\nreturn Telemetry\n",
  "src/shared/Config.luau": CONFIG,
  "assets/icon.png": null,
  "assets/thumbnail-1.png": null,
  "assets/thumbnail-2.png": null,
};

/** The app's logo as base64, standing in for a generated image. */
async function demoPng(): Promise<string> {
  const { default: url } = await import("../src/assets/logo.png");
  const blob = await (await fetch(url)).blob();
  const text = await new Promise<string>((done) => {
    const reader = new FileReader();
    reader.onload = () => done(String(reader.result));
    reader.readAsDataURL(blob);
  });
  return text.split(",")[1] ?? "";
}

const added = ORDER_BOARD.split("\n").length - ORDER_BOARD_BEFORE.split("\n").length;

export function codeAnswers(game: string, fresh: boolean): Record<string, (args: Record<string, unknown>) => unknown> {
  const mine = (a: Record<string, unknown>) => a.path === game;
  return {
    project_files: (a) => ({ files: mine(a) ? Object.keys(FILES).map((path) => ({ path, size: (FILES[path] ?? "x".repeat(48000)).length })) : [{ path: "default.project.json", size: 120 }], truncated: false }),
    read_project_file: (a) => {
      const file = String(a.file);
      const text = FILES[file];
      return { path: file, text: text ?? null, size: (text ?? "").length || 48000, binary: text === null, tooLarge: false, hash: `h-${file}` };
    },
    head_file: (a) => (a.file === "src/client/OrderBoard.luau" ? ORDER_BOARD_BEFORE : null),
    working_diff: (a) =>
      mine(a)
        ? [
            { path: "src/client/OrderBoard.luau", old_path: null, kind: "modified", additions: added, deletions: 0, binary: false, patch: "", truncated: false },
            { path: "assets/thumbnail-2.png", old_path: null, kind: "added", additions: 0, deletions: 0, binary: true, patch: "", truncated: false },
          ]
        : [],
    discard_change: () => undefined,
    write_project_file: (a) => ({ path: a.file, text: a.text, size: String(a.text).length, binary: false, tooLarge: false, hash: `h-${Date.now()}` }),
    repo_remote: (a) => (mine(a) && !fresh ? { url: "https://github.com/ana-makes/pet-bakery-rush.git", branch: "main", autoSync: true, ahead: 1, behind: 0 } : { url: null, branch: "main", autoSync: false, ahead: 0, behind: 0 }),
    set_repo_remote: (a) => ({ url: a.url ?? null, branch: "main", autoSync: Boolean(a.autoSync), ahead: 0, behind: 0 }),
    sync_repo: (a) => (a.auto ? null : { outcome: "pushed", commits: 1 }),
    git_token_status: () => (fresh ? { saved: false, hint: null } : { saved: true, hint: "…7fQe" }),
    save_git_token: () => ({ saved: true, hint: "…7fQe" }),
    forget_git_token: () => ({ saved: false, hint: null }),
    resolve_experience: () => ({ universeId: 6543210987, placeId: 1234567890, name: "Pet Bakery Rush" }),
    studio_status: () => ({ studios: [{ id: "s1", placeId: 1234567890 }], chosen: "s1", state: "Edit" }),
    studio_play: (a) => ({ playing: a.start, message: "" }),
    studio_output: () => ({
      output: ["  Pet Bakery Rush started", "  Orders.start", "ServerScriptService.Server.Streak:14: attempt to index nil with 'days'", "Stack Begin", "Script 'ServerScriptService.Server.Streak', Line 14", "Stack End"].join("\n"),
      truncated: false,
    }),
    server_host: () => "api.pilotblox.com",
    new_image: async (a) => ({ kind: a.kind, size: a.kind === "icon" ? "1024x1024" : "1536x1024", png: await demoPng(), priceUsd: 0.06 }),
    save_project_image: (a) => a.file,
  };
}
