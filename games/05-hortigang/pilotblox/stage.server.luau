-- HortiGang's server stage for PilotBlox's TikTok scenes. PilotBlox runs it
-- as a Script only inside the Studio play test it records; Rojo does not map
-- this folder, so it never ships. It shares the game's modules (the same Sim
-- table and Lobby the game runs), so every scene is the real game:
--
--  - the recorded player is played by the game's own Studio autopilot
--    (the "Autopilot" attribute Room:applyAutopilot reads: the bot AI plays
--    the hero, under a bot's name), so it fights, takes damage and charges
--    its super by hitting, like any player;
--  - a charged super is held until the take's cue (a player holding it for
--    the right moment), then the bot AI throws it at its own target;
--  - the farmer's stomp is the game's chaos event, called now instead of in
--    60-90 s, with the game's own roll for its kind answered "stomp".

local PilotBlox = ...

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local S = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Sim"))
local Lobby = require(ServerScriptService:WaitForChild("Server"):WaitForChild("Lobby"))

local stage = {}

-- The recorded player's room and seat.
local function seat()
	local player = PilotBlox.player()
	local room = player and Lobby.roomFor(player)
	local slot = room and room:slotOf(player)
	if not slot then
		return nil, nil
	end
	return room, slot
end

-- The game's Studio autopilot, kept on for the recorded player.
task.spawn(function()
	while true do
		local player = PilotBlox.player()
		if player and player:GetAttribute("Autopilot") ~= true then
			player:SetAttribute("Autopilot", true)
		end
		task.wait(0.5)
	end
end)

-- The nearest enemy hero of `hero` that can be hit (not a unit, not transformed).
local function nearestEnemy(world, hero)
	local best, bestDistance = nil, math.huge
	for _, other in world.heroes do
		if
			S.isTargetable(other)
			and other.team ~= hero.team
			and not S.CHARACTERS[other.character].unit
		then
			local d = S.hypot(other.pos.x - hero.pos.x, other.pos.y - hero.pos.y)
			if d < bestDistance then
				best, bestDistance = other, d
			end
		end
	end
	return best
end

-- Nothing solid (hay bales, crates) between the hero and the target.
local function clearPath(world, from, to): boolean
	local dx, dy = to.x - from.x, to.y - from.y
	local steps = math.ceil(S.hypot(dx, dy) / 0.5)
	for i = 1, steps - 1 do
		local f = i / steps
		if S.obstacleAt(world.obstacles, S.vec2(from.x + dx * f, from.y + dy * f), 0.3) then
			return false
		end
	end
	return true
end

-- Holding the super: the bot AI plays as always; while held, the recorded hero
-- does not throw a charged super yet. On the cue it throws it at the enemy
-- next to it, the input a player gives by pressing super toward that enemy.
local hold = true
local throw = false
local throwSince = 0
-- Distance to the enemy (sim units) at which each scene's super shows best:
-- the hero waits for it, up to THROW_WAIT seconds after the cue.
local WINDOW = {
	tomato = { 1.5, 3.2 },
	abduct = { 3, 6.5 },
	blender = { 0, 2.6 },
}
local THROW_WAIT = 3
local window = WINDOW.tomato
local computeBotInput = S.computeBotInput
S.computeBotInput = function(world, hero)
	local input = computeBotInput(world, hero)
	if not (hold or throw) then
		return input
	end
	local room, slot = seat()
	if not (room and room.world == world and slot.heroId == hero.id) then
		return input
	end
	local target = throw and hero.superCharge >= 1 and nearestEnemy(world, hero)
	local d = target and S.hypot(target.pos.x - hero.pos.x, target.pos.y - hero.pos.y)
	local good = d and d >= window[1] and d <= window[2] and clearPath(world, hero.pos, target.pos)
	if throw and hero.superCharge >= 1 and (good or os.clock() - throwSince > THROW_WAIT) then
		throw = false
		if target then
			-- Aimed where the enemy is going, as a player leads a moving target.
			local super = S.KITS[hero.character].super
			local speed = (super.projectile and super.projectile.speed) or super.speed
			local dx, dy = target.pos.x - hero.pos.x, target.pos.y - hero.pos.y
			local move = target.input and target.input.move
			if speed and move then
				local t = S.hypot(dx, dy) / speed
				local run = S.CHARACTERS[target.character].speed * t
				dx += move.x * run
				dy += move.y * run
			end
			input.aim = S.vec2(dx, dy)
		end
		input.super = true
		input.attack = false
	elseif hold then
		input.super = false
	end
	return input
end

-- Scenes about a super; the others let the hero throw it whenever the bot AI wants.
local SUPER_SCENES = { tomato = true, abduct = true, blender = true }

function stage.prepare(id: string)
	hold = SUPER_SCENES[id] == true
	throw = false
	window = WINDOW[id] or WINDOW.tomato
	local player = PilotBlox.player()
	if player then
		player:SetAttribute("Autopilot", true)
	end
	return "ok"
end

function stage.cue(name: string)
	if name == "super" then
		hold = false
		throw = true
		throwSince = os.clock()
		return "ok"
	elseif name == "stomp" then
		local room = seat()
		local world = room and room.world
		local chaos = world and world.chaos
		if not chaos then
			return "error: no chaos in this match"
		end
		if chaos.kind ~= nil then
			return "error: a chaos event is already under way"
		end
		-- The game draws the event's kind first (below 0.5: pumpkins). Walk its
		-- own random sequence to the next draw that is a stomp.
		local state = chaos.rngState
		for _ = 1, 64 do
			if S.nextRandom(state).value >= 0.5 then
				break
			end
			state = S.nextRandom(state).state
		end
		chaos.rngState = state
		chaos.nextAt = world.tick
		return "ok"
	end
	return "error: unknown cue " .. name
end

function stage.reset(_id: string)
	hold = true
	throw = false
	return "ok"
end

return stage
