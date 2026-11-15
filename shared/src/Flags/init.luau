--!strict
-- A/B experiments. Each player is placed in a variant by a stable hash of
-- their UserId, so the group never changes between sessions or servers.
--
-- Usage (server):
--   Flags.start({
--     shortTutorial = { variants = { control = 50, short = 50 } },
--   })
--   if Flags.is(player, "shortTutorial", "short") then ... end
--
-- The first time a player's variant is read, an exposure event
-- "exp_<experiment>_<variant>" goes to Telemetry, so results compare only
-- players who actually reached the tested code. Variants are also set as
-- player attributes "Flag_<experiment>" for client code to read.
-- To close an experiment, set `winner`; to pause it, set `active = false`.

local Players = game:GetService("Players")

local Core = require(script.Core)
local Telemetry = require(script.Parent.Telemetry)

local Flags = {}

local experiments: { [string]: Core.Experiment } = {}
local exposed: { [Player]: { [string]: boolean } } = {}
local started = false

local function setAttributes(player: Player)
	for name, experiment in experiments do
		player:SetAttribute("Flag_" .. name, Core.assign(name, experiment, player.UserId))
	end
end

function Flags.start(config: { [string]: Core.Experiment })
	assert(not started, "Flags.start called twice")
	started = true
	for name, experiment in config do
		Core.validate(name, experiment)
	end
	experiments = config

	Players.PlayerAdded:Connect(setAttributes)
	Players.PlayerRemoving:Connect(function(player)
		exposed[player] = nil
	end)
	for _, player in Players:GetPlayers() do
		setAttributes(player)
	end
end

function Flags.variant(player: Player, name: string): string
	local experiment = experiments[name]
	assert(experiment, `Unknown experiment "{name}"`)
	local variant = Core.assign(name, experiment, player.UserId)

	local seen = exposed[player]
	if not seen then
		seen = {}
		exposed[player] = seen
	end
	if not seen[name] and experiment.winner == nil and experiment.active ~= false then
		seen[name] = true
		Telemetry.event(player, `exp_{name}_{variant}`)
	end
	return variant
end

function Flags.is(player: Player, name: string, variant: string): boolean
	return Flags.variant(player, name) == variant
end

return Flags
