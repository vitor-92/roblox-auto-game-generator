-- Bait Buddy's showcase driver for PilotBlox's TikTok clips (scene format,
-- version 2). PilotBlox runs it as a LocalScript only inside the Studio play
-- test it records; Rojo does not map this folder, so it never ships.
--
-- The player is the BAIT (the robot partner holds the rod). Each scene dives,
-- asks the server stage (stage.server.luau) for the moment, plays it with
-- real keys and directs the camera: close on the grab, back out for the
-- result. Markers name the payoff; the take ends a moment after it.

local PilotBlox = ...

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Fishing = require(Shared:WaitForChild("Fishing"))
local Net = require(Shared:WaitForChild("Net"))
local Remotes = ReplicatedStorage:WaitForChild("FishRemotes")

local player = Players.LocalPlayer

local driver = {
	version = 2,
	scenes = {
		{
			id = "giant",
			title = "Peixe gigante fisgado",
			hook = "Fisguei um peixe GIGANTE",
			weight = 3,
			seconds = 20,
		},
		{
			id = "swallowed",
			title = "A isca é engolida",
			hook = "O peixe me ENGOLIU inteiro",
			weight = 2,
			seconds = 20,
		},
		{
			id = "shiny",
			title = "Peixe brilhante raro",
			hook = "Peguei um peixe SHINY: só 4% são assim",
			weight = 2,
			seconds = 18,
		},
		{
			id = "shark",
			title = "Fuga do tubarão",
			hook = "Um tubarão veio atrás de mim",
			weight = 2,
			seconds = 16,
		},
		{
			id = "snap",
			title = "A linha arrebenta no fim",
			hook = "Ele escapou no ÚLTIMO segundo",
			weight = 1,
			seconds = 18,
		},
	},
}

local CUES = { giant = "giant", swallowed = "swallowfish", shiny = "shiny", snap = "snapfish" }
local FIGHT_SECONDS = 16
local DIVE_TO = -9 -- a short line: the fight ends inside the clip

local latest = nil
local role: string? = nil
local connections = {}

-- One take's progress.
local take = {
	scene = "",
	cued = false,
	cuedAt = 0,
	hooked = false,
	hookedAt = 0,
	ending = 0, -- os.clock() when the take may end (after its payoff)
	snapAsked = false,
	snapNear = false,
	caught = 0,
	escaped = 0,
	swallowed = false,
	started = 0,
	fled = false,
	side = 0,
}

table.insert(
	connections,
	Remotes:WaitForChild("Snapshot").OnClientEvent:Connect(function(packet)
		if typeof(packet) == "buffer" then
			latest = Net.decode(packet, Fishing.SIZES)
		end
	end)
)
table.insert(
	connections,
	Remotes:WaitForChild("Event").OnClientEvent:Connect(function(kind, payload)
		if kind == "lobby" and typeof(payload) == "table" then
			role = nil
			for _, entry in payload do
				if entry.bait == player.UserId then
					role = "bait"
				elseif entry.rod == player.UserId then
					role = "rod"
				end
			end
		elseif kind == "catch" and typeof(payload) == "table" and take.scene ~= "" then
			local kg = tonumber(payload.kg) or 0
			if take.scene == "giant" then
				PilotBlox.mark(
					"giant_catch",
					string.format("Fisguei um peixe GIGANTE de %d kg", kg)
				)
			elseif take.scene == "shiny" then
				PilotBlox.mark("shiny_catch", "Peguei um peixe SHINY: só 4% são assim")
			elseif take.scene == "snap" or take.scene == "swallowed" then
				-- A catch, but not this scene's moment (the take counts only with it).
				PilotBlox.mark("catch", nil)
			else
				PilotBlox.mark("catch", string.format("%d kg pescados em dupla", kg))
			end
		end
	end)
)

-- At the dock and not fishing yet: stand at the first spot and press its key.
local function goFish(): string?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local lobby = workspace:FindFirstChild("Lobby")
	local spot = lobby and lobby:FindFirstChild("Spot1")
	local prompt = spot and spot:FindFirstChildWhichIsA("ProximityPrompt", true)
	if not root or not prompt or not prompt.Parent:IsA("BasePart") then
		task.wait(0.5)
		return nil
	end
	character:PivotTo(CFrame.new(prompt.Parent.Position + Vector3.new(0, 3, 2)))
	task.wait(0.4)
	return "key:" .. prompt.KeyboardKeyCode.Name
end

local function wanted(fish): boolean
	if take.scene == "giant" then
		return fish.giant
	elseif take.scene == "shiny" then
		return fish.shiny
	elseif take.scene == "swallowed" then
		return fish.size.id == "XL"
	end
	return fish.size.id == "L"
end

-- The staged fish (or, failing that, the nearest calm one).
local function target(snap)
	local best, bestDistance = nil, math.huge
	for _, fish in snap.fish do
		if fish.state ~= "flee" and fish.state ~= "hooked" then
			local d = math.abs(fish.x - snap.bait.x) + math.abs(fish.y - snap.bait.y)
			if wanted(fish) then
				d -= 1000
			end
			if d < bestDistance then
				best, bestDistance = fish, d
			end
		end
	end
	return best
end

local function towards(dx: number, dy: number): string?
	if math.abs(dx) < 1.2 and math.abs(dy) < 1.2 then
		return nil
	end
	if math.abs(dy) > math.abs(dx) then
		return string.format(
			"hold:%s:%d",
			if dy > 0 then "W" else "S",
			math.clamp(math.abs(dy) * 55, 120, 500)
		)
	end
	return string.format(
		"hold:%s:%d",
		if dx > 0 then "D" else "A",
		math.clamp(math.abs(dx) * 55, 120, 500)
	)
end

-- Fishing scenes: dive, call the fish, grab it as its mouth opens, then hold
-- the line (pull up against the fish) while the robot rod reels.
local function fishingStep(snap): string?
	if snap.phase == "free" and not take.hooked then
		if not take.cued then
			if snap.bait.y > DIVE_TO then
				return "hold:S:450"
			end
			take.cued = true
			take.cuedAt = os.clock()
			PilotBlox.dolly(26, 1.6)
			return "stage:" .. CUES[take.scene]
		end
		local fish = target(snap)
		local reach = fish and Fishing.reachDistance(fish, snap.bait)
		if reach then
			-- The game grabs the nearest fish in reach: wait until it is this one.
			local nearest = true
			for _, other in snap.fish do
				local d = other ~= fish and Fishing.reachDistance(other, snap.bait)
				if d and d < reach then
					nearest = false
				end
			end
			if nearest then
				PilotBlox.dolly(34, 0.5)
				return "key:Space"
			end
		end
		if fish and os.clock() - take.cuedAt > 2.5 then
			-- Not coming: swim in front of its mouth.
			local ahead = fish.vx
			return towards(
				fish.x + ahead * (fish.size.radius + 4) - snap.bait.x,
				fish.y - snap.bait.y
			)
		end
		task.wait(0.08)
		return nil
	end
	if snap.phase == "hooked" then
		if not take.hooked then
			take.hooked = true
			take.hookedAt = os.clock()
			if take.scene == "giant" then
				PilotBlox.mark("giant_hook", "Fisguei um peixe GIGANTE")
			else
				PilotBlox.mark("grab", nil)
			end
			-- A shiny fish stays close (its sparkle is the moment); others pull back to show the fight.
			PilotBlox.dolly(if take.scene == "shiny" then 32 else 18, 1.2)
			if take.scene ~= "swallowed" then
				-- This fish fights without swallowing (one of the game's outcomes).
				return "stage:calm"
			end
		end
		if snap.swallowed then
			if not take.swallowed then
				take.swallowed = true
				PilotBlox.mark("swallowed", "O peixe me ENGOLIU inteiro")
				PilotBlox.dolly(36, 0.6)
			end
			return "tap:Space:8"
		end
		if take.swallowed and not snap.swallowed then
			take.swallowed = false
			PilotBlox.mark("spit", "Fiz cócegas até ele me cuspir")
			PilotBlox.dolly(18, 0.8)
		end
		-- Near the pier, or once the fight has had its time on screen.
		if
			take.scene == "snap"
			and not take.snapAsked
			and (snap.line < 16 or os.clock() - take.hookedAt > 7)
		then
			take.snapAsked = true
			take.snapNear = snap.line < 16
			return "stage:snap"
		end
		-- Pull against the fish (up and away from where it swims): it pulls less.
		local fish = nil
		for _, candidate in snap.fish do
			if candidate.state == "hooked" then
				fish = candidate
			end
		end
		local away = if fish and fish.vx > 0 then "A" else "D"
		return "hold:W+" .. away .. ":500"
	end
	return nil
end

local function sharkStep(snap): string?
	if not take.cued then
		if snap.phase ~= "free" then
			task.wait(0.1)
			return nil
		end
		if snap.bait.y > -22 then
			return "hold:S:450"
		end
		take.cued = true
		take.cuedAt = os.clock()
		PilotBlox.dolly(30, 1.2)
		return "stage:shark"
	end
	if snap.phase ~= "free" then
		-- Caught by the shark: the game sends the bait back up.
		if take.ending == 0 then
			PilotBlox.mark("eaten", "O tubarão me pegou")
			take.ending = os.clock() + 2.2
		end
		return nil
	end
	local shark = snap.sharks[1]
	if not shark then
		task.wait(0.1)
		return nil
	end
	local dx = shark.x - snap.bait.x
	if take.side == 0 then
		take.side = if dx > 0 then 1 else -1
	end
	if take.fled and dx * take.side < 0 then
		-- It went past below: the bait got away.
		PilotBlox.mark("shark_escape", "O tubarão passou raspando")
		-- Stay close on the bait, safe, as the shark swims off.
		PilotBlox.dolly(22, 1)
		take.ending = os.clock() + 3
		return nil
	end
	if not take.fled and math.abs(dx) < 12 then
		take.fled = true
		PilotBlox.dolly(16, 0.6)
	end
	if take.fled then
		return "hold:W:350"
	end
	task.wait(0.05)
	return nil
end

-- Fishing as the bait, at rest between fish.
function driver.ready(): boolean
	return role == "bait" and latest ~= nil and latest.phase == "free"
end

function driver.begin(id: string)
	local snap = latest
	take = {
		scene = id,
		cued = false,
		cuedAt = 0,
		hooked = false,
		hookedAt = 0,
		ending = 0,
		snapAsked = false,
		snapNear = false,
		caught = if snap then snap.caught else 0,
		escaped = if snap then snap.escaped else 0,
		swallowed = false,
		started = os.clock(),
		fled = false,
		side = 0,
	}
	-- What PilotBlox measures as on screen: the bait (the game draws the sea
	-- on the z = 0 plane, the camera 82 studs in front). The point sits a
	-- little towards the camera so a fish swallowing the bait, the scene's
	-- moment, does not count as hiding it.
	PilotBlox.subject(function(): Vector3?
		local now = latest
		return if now then Vector3.new(now.bait.x, now.bait.y, 12) else nil
	end)
end

function driver.step(): string?
	local snap = latest
	if role ~= "bait" or not snap then
		return goFish()
	end
	if take.scene == "" then
		-- Between takes (off camera): a fight left from the last take is pulled in.
		if snap.phase == "hooked" then
			return "hold:W:600"
		end
		task.wait(0.2)
		return nil
	end
	if take.ending > 0 then
		if os.clock() >= take.ending then
			return "done"
		end
		task.wait(0.1)
		return nil
	end
	-- The payoff of a fishing scene: landed or got away.
	if snap.caught > take.caught then
		take.ending = os.clock() + 3
		PilotBlox.dolly(12, 1.2)
		return nil
	end
	if snap.escaped > take.escaped then
		if take.scene == "snap" then
			PilotBlox.mark(
				"snap",
				if take.snapNear then "Ele escapou no ÚLTIMO segundo" else "A linha arrebentou!"
			)
		else
			PilotBlox.mark("escaped", "Quase! Ele escapou")
		end
		take.ending = os.clock() + 2.5
		PilotBlox.dolly(10, 0.8)
		return nil
	end
	if take.hooked and os.clock() - take.hookedAt > FIGHT_SECONDS then
		-- A long fight: the clip has had its moment.
		take.ending = os.clock()
		return nil
	end
	if take.scene == "shark" then
		return sharkStep(snap)
	end
	return fishingStep(snap)
end

function driver.finish(_id: string)
	take.scene = ""
end

function driver.stop()
	for _, connection in connections do
		connection:Disconnect()
	end
end

return driver
