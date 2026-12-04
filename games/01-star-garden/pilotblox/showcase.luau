-- Star Garden's showcase driver for PilotBlox's TikTok clips (scene format,
-- version 2). PilotBlox runs it as a LocalScript only inside the Studio play
-- test it records; Rojo does not map this folder, so it never ships.
--
-- Two scenes. "nebula": the server stage (stage.server.luau) grows the
-- garden and calls a meteor shower, this driver films it. The camera waits
-- low near the plant, against the sky; when the game's meteor appears it
-- zooms in on it and follows it down, widening onto the plant as it lands,
-- then holds on the mutation and backs out to show the garden. "build": the
-- avatar builds a cottage in its house area with the Place remote, the
-- camera pulling back as it rises. Markers come from the game's own state: a
-- tile's Mutations attribute, the meteors in Workspace.Meteors, the Place
-- remote's answers.

local PilotBlox = ...

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local player = Players.LocalPlayer
local clientScripts = player:WaitForChild("PlayerScripts"):WaitForChild("Client")
local ClientState = require(clientScripts:WaitForChild("ClientState"))

local driver = {
	version = 2,
	scenes = {
		{
			id = "nebula",
			title = "Meteoro deixa a abóbora nebulosa",
			hook = "Olha o que vem na direção da minha ABÓBORA…",
			weight = 3,
			seconds = 12,
			subject = "a abóbora azul e o meteoro que desce sobre ela",
			promise = "um meteoro com rastro de fogo desce sobre a abóbora azul e ela fica rosa",
		},
		{
			id = "build",
			title = "Casa de cristal construída",
			hook = "Uma casa inteira em SEGUNDOS…",
			weight = 2,
			seconds = 12,
			subject = "a casinha de paredes roxas e telhado de cristal azul subindo bloco a bloco",
			promise = "as paredes roxas sobem bloco a bloco e um telhado de cristal azul fecha a casa",
		},
	},
}

-- The tile the stage makes the hero (see stage.server.luau).
local HERO = 9
-- ShowerService drops each meteor from this offset above its landing point.
local METEOR_OFFSET = Vector3.new(40, 140, 25)
local METEOR_FROM = Vector3.new(METEOR_OFFSET.X, 0, METEOR_OFFSET.Z).Unit
local BEHIND_YAW = math.atan2(-METEOR_FROM.Z, -METEOR_FROM.X)
local FALL_SECONDS = 1.6 -- ShowerService's FALL_SECONDS (Quad In)

---------------------------------------------------------------------------
-- Camera rig: a shot orbits a focus point; moving to a new shot eases. A
-- track follows a falling meteor from where the camera stands.
---------------------------------------------------------------------------

type Shot = {
	focus: Vector3,
	yaw: number,
	dist: number,
	height: number,
	lookUp: number,
	fov: number,
	spin: number,
	rate: number,
}

type Track = {
	part: BasePart,
	start: Vector3,
	goal: Vector3,
	head: Vector3,
	started: number,
	since: number, -- when the camera started following it
	fromLook: Vector3,
	fromFov: number,
}

local rig = {
	shot = nil :: Shot?,
	track = nil :: Track?,
	pos = nil :: Vector3?,
	look = nil :: Vector3?,
	fov = 70,
	shakeFrom = 0,
}

local TRACK_SPAN = 9 -- studs kept in frame around the meteor while it is high
local SHAKE_SECONDS = 0.6

-- The camera shakes for a moment when a meteor lands.
local function shake()
	rig.shakeFrom = os.clock()
end

local function shaken(cframe: CFrame): CFrame
	local left = 1 - (os.clock() - rig.shakeFrom) / SHAKE_SECONDS
	if left <= 0 then
		return cframe
	end
	local amount = 0.6 * left * left
	return cframe
		* CFrame.new((math.random() - 0.5) * amount, (math.random() - 0.5) * amount, 0)
		* CFrame.Angles(0, 0, (math.random() - 0.5) * amount * 0.12)
end

-- Zoomed on the meteor while it is high; as it nears what it falls on, the
-- aim moves between the two and the lens widens to hold both. The meteor's
-- place follows the game's tween, so the camera stays smooth.
local function trackFrame(track: Track, at: Vector3): (CFrame, number)
	local since = os.clock() - track.started
	local alpha = math.clamp(since / FALL_SECONDS, 0, 1)
	local meteor = if track.part.Parent
		then track.start:Lerp(track.goal, alpha * alpha)
		else track.goal
	local toMeteor = (meteor - at).Unit
	local toHead = (track.head - at).Unit
	local angle = math.deg(math.acos(math.clamp(toMeteor:Dot(toHead), -1, 1)))
	local near = math.clamp((64 - angle) / 40, 0, 1)
	near = near * near * (3 - 2 * near)
	local aim = toMeteor:Lerp((toMeteor + toHead).Unit, near).Unit
	local tele = 2 * math.deg(math.atan(TRACK_SPAN / (meteor - at).Magnitude))
	local fov = math.clamp(tele + (angle * 1.3 + 24 - tele) * near, 16, 75)
	-- Eased in from the shot the camera had when the meteor appeared.
	local blend = math.clamp((os.clock() - track.since) / 0.35, 0, 1)
	blend = blend * blend * (3 - 2 * blend)
	rig.look = track.fromLook:Lerp(at + aim * 30, blend)
	rig.fov = track.fromFov + (fov - track.fromFov) * blend
	return shaken(CFrame.lookAt(at, rig.look :: Vector3)), rig.fov
end

local function frame(dt: number): (CFrame?, number?)
	local track = rig.track
	if track and rig.pos then
		return trackFrame(track, rig.pos :: Vector3)
	end
	local shot = rig.shot
	if not shot then
		return nil, nil
	end
	shot.yaw += shot.spin * dt
	local pos = shot.focus
		+ Vector3.new(math.cos(shot.yaw) * shot.dist, shot.height, math.sin(shot.yaw) * shot.dist)
	local look = shot.focus + Vector3.new(0, shot.lookUp, 0)
	local current, currentLook = rig.pos, rig.look
	if not current or not currentLook then
		rig.pos, rig.look, rig.fov = pos, look, shot.fov
	else
		local alpha = 1 - math.exp(-shot.rate * dt)
		rig.pos = current:Lerp(pos, alpha)
		rig.look = currentLook:Lerp(look, alpha)
		rig.fov += (shot.fov - rig.fov) * alpha
	end
	return shaken(CFrame.lookAt(rig.pos :: Vector3, rig.look :: Vector3)), rig.fov
end

local function shoot(shot: Shot)
	rig.track = nil
	-- Keep the angle the camera has reached, so a new shot never swings round.
	local current = rig.shot
	if current and shot.yaw ~= shot.yaw then
		shot.yaw = current.yaw
	end
	rig.shot = shot
end

local function keepYaw(): number
	return 0 / 0 -- NaN: shoot() keeps the current angle
end

-- From the ground near the plant, looking up towards where the meteors come
-- from: the plant stands against the sky in the lower part of the frame.
-- `turn` swings the camera off the meteors' line, in degrees.
local function lowShot(
	focus: Vector3,
	ground: number,
	dist: number,
	pitch: number,
	fov: number,
	turn: number
): Shot
	local height = ground + 1.4 - focus.Y
	return {
		focus = focus,
		yaw = BEHIND_YAW + math.rad(turn),
		dist = dist,
		height = height,
		lookUp = height + dist * math.tan(math.rad(pitch)),
		fov = fov,
		spin = 0,
		rate = 60,
	}
end

local function revealShot(focus: Vector3): Shot
	return {
		focus = focus,
		yaw = keepYaw(),
		dist = 19,
		height = 11,
		lookUp = -1,
		fov = 66,
		spin = 0.3,
		rate = 1.4,
	}
end

---------------------------------------------------------------------------
-- The garden, as the client sees it.
---------------------------------------------------------------------------

local function myTiles(): Folder?
	local index = player:GetAttribute("Plot")
	local map = Workspace:FindFirstChild("Map")
	local plots = map and map:FindFirstChild("Plots")
	local plot = plots and plots:FindFirstChild(`Plot_{index}`)
	local tiles = plot and plot:FindFirstChild("Tiles")
	return if tiles and tiles:IsA("Folder") then tiles else nil
end

local function tileOf(index: number): BasePart?
	local tiles = myTiles()
	local tile = tiles and tiles:FindFirstChild(`Tile_{index}`)
	return if tile and tile:IsA("BasePart") then tile else nil
end

-- Where GardenClient draws a ripe plant's head on this tile.
local function headOf(tile: BasePart): Vector3
	local plantId = tile:GetAttribute("Plant")
	local plant = if typeof(plantId) == "string" then Config.plants[plantId] else nil
	local rarity = if plant then table.find(Config.rarities, plant.rarity) or 1 else 1
	local stem = 1.6 + rarity * 0.35
	local head = 0.8 + rarity * 0.25
	return tile.Position + Vector3.new(0, tile.Size.Y / 2 + stem + head * 0.6, 0)
end

-- Where ShowerService lands a meteor on this tile.
local function landingOf(tile: BasePart): Vector3
	return tile.Position + Vector3.new(0, tile.Size.Y / 2 + 1.3, 0)
end

local function mutationsOf(tile: BasePart): { string }
	local text = tile:GetAttribute("Mutations")
	if typeof(text) ~= "string" or text == "" then
		return {}
	end
	return string.split(text, ",")
end

local function meteors(): Instance?
	return Workspace:FindFirstChild("Meteors")
end

local function myPlotBase(): BasePart?
	local index = player:GetAttribute("Plot")
	local map = Workspace:FindFirstChild("Map")
	local plots = map and map:FindFirstChild("Plots")
	local plot = plots and plots:FindFirstChild(`Plot_{index}`)
	local base = plot and plot:FindFirstChild("Base")
	return if base and base:IsA("BasePart") then base else nil
end

-- A small cottage in the house area (BuildRules cells): plank walls two
-- high with a door and crystal windows, a gable roof of crystal ramps
-- (the "wedge" shape; rotation 2 rises towards the back, 0 towards the
-- front). Placed block by block with the Place remote, as build mode does
-- on each tap. Each cell is { x, y, z, block, shape, rotation }.
local function cottage(): { { any } }
	local cells = {}
	for y = 0, 1 do
		for x = 6, 9 do
			for z = 4, 7 do
				local edge = x == 6 or x == 9 or z == 4 or z == 7
				local door = x == 7 and z == 4
				if edge and not door then
					local window = y == 1
						and (
							(z == 4 and x == 8)
							or (z == 7 and (x == 7 or x == 8))
							or ((x == 6 or x == 9) and (z == 5 or z == 6))
						)
					local block = if window then "crystal_block" else "star_plank"
					table.insert(cells, { x, y, z, block, "cube", 0 })
				end
			end
		end
	end
	for x = 6, 9 do
		table.insert(cells, { x, 2, 4, "crystal_block", "wedge", 2 })
		table.insert(cells, { x, 2, 5, "crystal_block", "cube", 0 })
		table.insert(cells, { x, 2, 6, "crystal_block", "cube", 0 })
		table.insert(cells, { x, 2, 7, "crystal_block", "wedge", 0 })
	end
	for x = 6, 9 do
		table.insert(cells, { x, 3, 5, "crystal_block", "wedge", 2 })
		table.insert(cells, { x, 3, 6, "crystal_block", "wedge", 0 })
	end
	return cells
end

-- Where the cottage stands, in the world.
local function cottageCentre(): Vector3
	local base = myPlotBase()
	return if base then (base.CFrame * CFrame.new(24, 6.5, -8)).Position else Vector3.zero
end

---------------------------------------------------------------------------
-- One take.
---------------------------------------------------------------------------

local take = {
	scene = "",
	cued = false,
	ending = 0, -- os.clock() when the take may end (after its payoff)
	deadline = 0,
	started = 0,
	spawns = {} :: { [BasePart]: { start: Vector3, at: number } },
	focus = Vector3.zero,
	ground = 1,
	tracked = false,
}
local connections: { RBXScriptConnection } = {}

local function disconnect()
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
end

local function payoff(label: string, hook: string, after: number)
	PilotBlox.mark(label, hook)
	take.ending = os.clock() + after
end

-- The low shot of this take's plant, eased into at `rate`.
local function plantShot(dist: number, rate: number): Shot
	local shot = lowShot(take.focus, take.ground, dist, 40, 75, 25)
	shot.rate = rate
	return shot
end

local function later(seconds: number, scene: string, shot: Shot)
	task.delay(seconds, function()
		if take.scene == scene then
			shoot(shot)
		end
	end)
end

-- The hero plant takes a meteor.
local function onHeroMutated(tile: BasePart)
	if take.scene ~= "nebula" then
		return
	end
	shake()
	if table.find(mutationsOf(tile), "nebula") and take.ending == 0 then
		payoff("nebula", "Abóbora NEBULOSA x30!", 6)
		-- Back to the framing it had before: blue then, pink now.
		shoot(plantShot(9, 5))
		later(2, "nebula", revealShot(take.focus))
	end
end

-- Follows the first meteor thrown at the hero plant.
local function startTrack(meteor: BasePart)
	-- Where and when it started falling (seen when it was added).
	local spawn = take.spawns[meteor] or { start = meteor.Position, at = os.clock() }
	local goal = spawn.start - METEOR_OFFSET
	local tile = tileOf(HERO)
	if not tile or (landingOf(tile) - goal).Magnitude > 2 then
		return
	end
	take.tracked = true
	local at = rig.pos or goal
	local look = rig.look or goal
	rig.track = {
		part = meteor,
		start = spawn.start,
		goal = goal,
		head = take.focus,
		started = spawn.at,
		since = os.clock(),
		fromLook = at + (look - at).Unit * 30,
		fromFov = rig.fov,
	}
	-- The strike: the meteor (as the server moves it) is about to land.
	-- The impact: the meteor about to touch the pumpkin (its last replicated
	-- spot above it), or ShowerService destroying it as it lands.
	local function impact()
		if take.scene ~= "nebula" or take.ending > 0 then
			return
		end
		shake()
		payoff("nebula", "Abóbora NEBULOSA x30!", 6)
		-- Wide and level enough that the whole pink pumpkin stays in.
		local wide = lowShot(take.focus, take.ground, 14, 6, 70, 25)
		wide.rate = 6
		later(0.25, "nebula", wide)
		later(2.75, "nebula", revealShot(take.focus))
	end
	local struck = false
	local strike: RBXScriptConnection
	strike = meteor:GetPropertyChangedSignal("Position"):Connect(function()
		local away = (meteor.Position - goal).Magnitude
		if away < 60 and not struck then
			struck = true
			PilotBlox.mark("strike", nil)
		end
		if away < 18 then
			strike:Disconnect()
			impact()
		end
	end)
	table.insert(connections, strike)
	table.insert(
		connections,
		meteor.AncestryChanged:Connect(function()
			if meteor.Parent == nil then
				impact()
			end
		end)
	)
end

local function watchMeteors()
	local folder = meteors()
	if not folder then
		return
	end
	table.insert(
		connections,
		folder.ChildAdded:Connect(function(child)
			if take.scene ~= "nebula" or not child:IsA("BasePart") then
				return
			end
			if child.Name == "ShowerMeteor" then
				take.spawns[child] = { start = child.Position, at = os.clock() }
				if not take.tracked then
					startTrack(child)
				end
			end
		end)
	)
end

local function watchHero()
	local tile = tileOf(HERO)
	if not tile then
		return
	end
	table.insert(
		connections,
		tile:GetAttributeChangedSignal("Mutations"):Connect(function()
			onHeroMutated(tile)
		end)
	)
end

-- Places the cottage as fast as build mode lets a player tap: the Place
-- remote takes a burst of 12 and then 8 a second, so the first blocks go
-- down at once and the rest just under that pace (each tap its own call,
-- as in build mode). Marks the first block and the finished house.
local function onHouseDone()
	payoff("house", "CASA PRONTA!", 3.2)
	-- And walks in through the door (cell x 7, z 4).
	local base = myPlotBase()
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if base and humanoid then
		humanoid:MoveTo((base.CFrame * CFrame.new(22, 3, -10)).Position)
	end
end

local function buildCottage()
	local scene = take.scene
	local cells = cottage()
	local answered = 0
	for index, cell in cells do
		if take.scene ~= scene then
			return
		end
		task.spawn(function()
			local result = ClientState.invoke("Place", table.unpack(cell))
			answered += 1
			if take.scene ~= scene then
				return
			end
			if not (result and result.ok) then
				print("PilotBlox build: block not placed", index, result and result.error)
			elseif index == 1 then
				PilotBlox.mark("build", nil)
			end
			if answered == #cells and take.ending == 0 then
				onHouseDone()
			end
		end)
		task.wait(if index < 10 then 0.06 else 0.13)
	end
end

function driver.ready(): boolean
	local character = player.Character
	return take.scene == ""
		and player:GetAttribute("Plot") ~= nil
		and ClientState.stats ~= nil
		and character ~= nil
		and character:FindFirstChild("HumanoidRootPart") ~= nil
		and meteors() ~= nil
		and tileOf(HERO) ~= nil
end

function driver.begin(id: string)
	disconnect()
	take = {
		scene = id,
		cued = false,
		ending = 0,
		deadline = os.clock() + 16,
		started = os.clock(),
		spawns = {},
		focus = Vector3.zero,
		ground = 1,
		tracked = false,
	}
	rig.pos, rig.look, rig.shot, rig.track = nil, nil, nil, nil
	watchMeteors()
	watchHero()
	local hero = tileOf(HERO)
	take.ground = if hero then hero.Position.Y - hero.Size.Y / 2 - 0.3 else 1
	if id == "build" then
		take.focus = cottageCentre()
		local base = myPlotBase()
		-- From the door's side (the plot's front), a little off to one side.
		local front = if base then base.CFrame.LookVector else METEOR_FROM
		shoot({
			focus = take.focus,
			yaw = math.atan2(front.Z, front.X) - 0.45,
			dist = 22,
			height = 8,
			lookUp = -2,
			fov = 66,
			spin = 0.09,
			rate = 60,
		})
		-- Pulls back as the walls rise, so the whole house is in at the end
		-- (the clip is narrow: 16 studs of house need some 35 studs away).
		later(1, "build", {
			focus = take.focus + Vector3.new(0, 1.5, 0),
			yaw = keepYaw(),
			dist = 36,
			height = 15,
			lookUp = 0,
			fov = 70,
			spin = 0.09,
			rate = 0.6,
		})
	else
		take.focus = if hero then headOf(hero) else Vector3.zero
		shoot(plantShot(12, 60))
		shoot(plantShot(9, 0.9)) -- a slow push in while the meteor comes
	end
	PilotBlox.camera(function(_cf, dt)
		return frame(dt)
	end)
	-- What PilotBlox measures as on screen: the meteor while the camera
	-- follows it, else the plant, or the house's face towards the camera
	-- (its middle is inside its own walls, which would count as hidden).
	PilotBlox.subject(function(): Vector3
		local track = rig.track
		if track and track.part.Parent then
			return track.part.Position
		end
		if take.scene == "build" then
			local away = (Workspace.CurrentCamera.CFrame.Position - take.focus)
				* Vector3.new(1, 0, 1)
			return if away.Magnitude > 1 then take.focus + away.Unit * 10 else take.focus
		end
		return take.focus
	end)
end

function driver.step(): string?
	if take.scene == "" then
		task.wait(0.2)
		return nil
	end
	if take.ending > 0 and os.clock() >= take.ending then
		return "done"
	end
	if os.clock() > take.deadline and take.ending == 0 then
		return "done" -- the moment never came; the take has no payoff
	end
	if not take.cued then
		if take.scene == "build" then
			take.cued = true
			task.spawn(buildCottage)
			return nil
		end
		-- A beat of build-up on the plant before the shower is called.
		if os.clock() < take.started + 1.2 then
			task.wait(0.1)
			return nil
		end
		take.cued = true
		return "stage:" .. take.scene
	end
	task.wait(0.1)
	return nil
end

function driver.finish(_id: string)
	take.scene = ""
	disconnect()
	PilotBlox.camera(nil)
	rig.shot, rig.track = nil, nil
end

function driver.stop()
	disconnect()
end

return driver
