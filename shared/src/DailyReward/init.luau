--!strict
-- Daily login reward with streaks. Claimed automatically when the player's
-- profile loads; the player is told through the "Notify" remote (shown by
-- UIKit.listenToServer on the client).
--
-- Usage (server, after PlayerData.start):
--   DailyReward.start({
--     rewards = {
--       function(player, data) data.coins += 100; return "100 coins" end,
--       ...
--     },
--     loop = false, -- after the last reward, keep giving it (false) or restart (true)
--   })
--
-- State lives in the profile data under `daily`. A streak broken today can
-- be restored with DailyReward.restore (the "save streak" product).

local Core = require(script.Core)
local Net = require(script.Parent.Net)
local PlayerData = require(script.Parent.PlayerData)
local Telemetry = require(script.Parent.Telemetry)

export type Reward = (player: Player, data: { [string]: any }) -> string
export type Config = { rewards: { Reward }, loop: boolean?, dataKey: string? }

local DailyReward = {}

local config: Config = { rewards = {} }
local key = "daily"
local started = false

local function today(): number
	return os.time() // 86400
end

local function stateOf(data: { [string]: any }): Core.State
	local state = data[key]
	if typeof(state) ~= "table" then
		state = Core.new()
		data[key] = state
	end
	return state
end

local function claim(player: Player, data: { [string]: any })
	local claimed, state = Core.claim(stateOf(data), today())
	if not claimed then
		return
	end

	local index = Core.rewardIndex(state.streak, #config.rewards, config.loop)
	local ok, description = pcall(config.rewards[index], player, data)
	if not ok then
		-- Leave the day unclaimed so the next join tries again.
		warn("[DailyReward] reward failed", index, description)
		return
	end
	data[key] = state
	Telemetry.event(player, "daily_claim", state.streak)
	Net.fire(player, "Notify", `Day {state.streak} reward: {description}`, "success")

	if state.lostStreak then
		Telemetry.event(player, "streak_lost", state.lostStreak)
	end
end

function DailyReward.start(newConfig: Config)
	assert(not started, "DailyReward.start called twice")
	assert(#newConfig.rewards > 0, "DailyReward needs at least one reward")
	started = true
	config = newConfig
	key = newConfig.dataKey or "daily"
	Net.declare("Notify")
	PlayerData.onLoaded(claim)
end

function DailyReward.streak(player: Player): number
	local data = PlayerData.get(player)
	return if data then stateOf(data).streak else 0
end

-- Streak lost today that can still be restored, or nil.
function DailyReward.lostStreak(player: Player): number?
	local data = PlayerData.get(player)
	if not data then
		return nil
	end
	local state = stateOf(data)
	return if Core.canRestore(state, today()) then state.lostStreak else nil
end

-- For use inside a product grant: validate with lostStreak first, since
-- this errors when there is nothing to restore.
function DailyReward.restore(player: Player)
	local data = PlayerData.get(player)
	assert(data, "profile not loaded")
	data[key] = Core.restore(stateOf(data), today())
	Telemetry.event(player, "streak_restored")
	Net.fire(player, "Notify", `Streak restored: day {data[key].streak}!`, "success")
end

return DailyReward
