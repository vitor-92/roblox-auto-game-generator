-- Bait Buddy's server stage for PilotBlox's TikTok scenes. PilotBlox runs it
-- as a Script only inside the Studio play test it records; Rojo does not map
-- this folder, so it never ships. It shares the game's modules, so it sets
-- up each scene with the game's own rules: every fish, shark and snap below
-- is something the real game produces, only sooner and closer to the bait.

local PilotBlox = ...

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Session = require(Shared:WaitForChild("Session"))
local Fishing = require(Shared:WaitForChild("Fishing"))

local PIER, REEF = 1, 2

-- The game keeps its sessions in a local table; they show up here when they step.
local live = PilotBlox.track(Session, "step")
local stage = {}
local restore: (() -> ())? = nil
-- The fish the last cue brought, taken out again after the take.
local brought: any = nil

local function mine()
	local player = PilotBlox.player()
	if not player then
		return nil
	end
	for session in live do
		if session:roleOf(player.UserId) then
			return session
		end
	end
	return nil
end

local function sizeOf(id: string)
	for _, size in Fishing.SIZES do
		if size.id == id then
			return size
		end
	end
	return Fishing.SIZES[1]
end

-- Moves the session to a spot of the game (the reef has its sharks).
local function goTo(spot: number)
	local session = mine()
	if session and session.sim.spotIndex ~= spot and session.sim.phase ~= "hooked" then
		session:setSpot(spot)
	end
end

-- One fish of the wanted kind coming to look at the bait from open water:
-- the same "curious" approach any fish makes near the bait. It takes the
-- place of the farthest fish, so the school keeps its size.
local function bring(sizeId: string, options: { giant: boolean?, shiny: boolean? }?)
	local session = mine()
	if not session or session.sim.phase ~= "free" then
		return "error: no free session"
	end
	local sim = session.sim
	local bait = sim.bait
	local farthest, far = nil, -1
	for _, fish in sim.fish do
		local d = math.abs(fish.x - bait.x) + math.abs(fish.y - bait.y)
		if d > far then
			farthest, far = fish, d
		end
	end
	if farthest then
		table.remove(sim.fish, table.find(sim.fish, farthest))
	end
	-- Fish already next to the bait swim a little farther off, so the bait
	-- meets the one this scene is about.
	for _, other in sim.fish do
		if math.abs(other.x - bait.x) < 16 and math.abs(other.y - bait.y) < 10 then
			other.x = bait.x + (if other.x >= bait.x then 1 else -1) * 26
		end
	end
	local size = sizeOf(sizeId)
	local fish = sim:spawnFish(false)
	local side = if bait.x > 0 then -1 else 1
	local roll = if options and options.giant then 0.97 else 0.4 + 0.4 * sim.rand()
	local shiny = options ~= nil and options.shiny == true
	local kg = (size.kg[1] + (size.kg[2] - size.kg[1]) * roll) * (if shiny then 1.5 else 1)
	fish.size = size
	fish.species = sim.spot.id .. "_" .. size.id .. fish.form
	fish.giant = roll >= Fishing.TUNING.giantFrom
	fish.shiny = shiny
	fish.kg = math.floor(kg * 10 + 0.5) / 10
	fish.x = bait.x + side * (size.radius + 10)
	fish.y = bait.y - 0.5
	fish.homeY = fish.y
	fish.vx = -side * size.speed
	fish.state = "curious"
	fish.timer = 0
	brought = fish
	return "ok"
end

-- Scenes that are not about swallowing: the hooked fish never swallows the
-- bait (the game rolls it once per hook; here the roll is "no" from the first
-- frame, which the driver's "calm" cue alone reached too late now and then).
local NO_SWALLOW = { giant = true, shiny = true, snap = true }
local guard: RBXScriptConnection? = nil

function stage.prepare(id: string)
	goTo(if id == "shark" then REEF else PIER)
	if id == "shark" then
		-- The bait starts at the depth where the reef's shark hunts (placed there,
		-- as a player would swim down first), so the take opens on the chase.
		local session = mine()
		if session and session.sim.phase == "free" then
			session.sim.bait.y = -22
		end
	end
	if NO_SWALLOW[id] and not guard then
		guard = RunService.Stepped:Connect(function()
			local session = mine()
			local sim = session and session.sim
			if sim and sim.phase == "hooked" and not sim.swallowed then
				sim.swallowDone = true
			end
			-- Giant scene: once the giant is on its way, the small fish near the
			-- bait swim off (the game's own "flee"), so the grab takes the giant.
			-- On the line, the giant rests between its dashes (the game's own
			-- rest, its roll answered "rest" every time), so the robot reels it
			-- to the pier inside the clip.
			if
				id == "giant"
				and sim
				and sim.phase == "hooked"
				and sim.hooked == brought
				and not sim.dashing
			then
				sim.dashTimer = math.max(sim.dashTimer, 1)
				sim.telling = false
			end
			if id == "giant" and sim and sim.phase == "free" and brought then
				for _, fish in sim.fish do
					if
						fish ~= brought
						and fish.state ~= "flee"
						and math.abs(fish.x - sim.bait.x) < 22
						and math.abs(fish.y - sim.bait.y) < 14
					then
						fish.state = "flee"
						fish.timer = 2.5
						fish.vx = (if fish.x >= sim.bait.x then 1 else -1) * fish.size.speed * 2.2
					end
				end
			end
		end)
	end
	return "ok"
end

function stage.cue(name: string)
	local session = mine()
	if not session then
		return "error: not fishing"
	end
	local sim = session.sim
	if name == "giant" then
		return bring("XL", { giant = true })
	elseif name == "shiny" then
		-- A medium shiny: as rare as any shiny (4%), and it lands inside the clip.
		return bring("M", { shiny = true })
	elseif name == "snapfish" then
		return bring("L")
	elseif name == "swallowfish" then
		-- Huge fish swallow the bait now and then while hooked; this one does it
		-- on its first chance (the game's own roll, answered "yes").
		local result = bring("XL")
		local rand = sim.rand
		sim.rand = function()
			if sim.phase == "hooked" and not sim.swallowed and not sim.swallowDone then
				return 0
			end
			return rand()
		end
		restore = function()
			sim.rand = rand
		end
		return result
	elseif name == "calm" then
		-- The hooked fish fights without swallowing the bait: the game's roll
		-- answered "no" for this fish.
		if sim.phase == "hooked" then
			sim.swallowDone = true
		end
		return "ok"
	elseif name == "snap" then
		-- The fish dashes as it reaches the dock and the line gives way: the
		-- game's own snap after a dash at full tension.
		if sim.phase == "hooked" then
			sim.dashing = true
			sim.dashTimer = 1
			sim.dashStrength = 3
			sim.tension = 1
			sim.overTension = Fishing.TUNING.snapGrace
		end
		return "ok"
	elseif name == "shark" then
		local shark = sim.sharks[1]
		if not shark then
			return "error: no shark here"
		end
		local side = if sim.bait.x > 0 then -1 else 1
		shark.wait = 0
		shark.x = sim.bait.x + side * 30
		shark.y = math.min(sim.bait.y, Fishing.SHARK.ceiling - 2)
		shark.vx = -side * math.abs(sim.spot.sharkSpeed)
		return "ok"
	end
	return "error: unknown cue " .. name
end

function stage.reset(id: string)
	if guard then
		guard:Disconnect()
		guard = nil
	end
	if restore then
		restore()
		restore = nil
	end
	-- The staged fish leaves with its scene (unless it is still on the line),
	-- so a giant does not swim through the next one.
	local session = mine()
	if brought and session then
		local index = table.find(session.sim.fish, brought)
		if index and brought.state ~= "hooked" then
			table.remove(session.sim.fish, index)
			session.sim:spawnFish(false)
		end
	end
	brought = nil
	if id == "shark" then
		goTo(PIER)
	end
	return "ok"
end

return stage
