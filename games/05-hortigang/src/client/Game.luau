--!nocheck
-- Renders a world: heroes, projectiles, zones, effects, HUD and camera. Does not run
-- the simulation; the Match driver feeds it worlds and events. Port of game/game.ts.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Lighting = game:GetService("Lighting")

local S = require(ReplicatedStorage.Shared.Sim)
local Coords = require(script.Parent.Render.Coords)
local G = require(script.Parent.Render.Scene3)
local Models = require(script.Parent.Models)
local Sound = require(script.Parent.Sound)
local Locale = require(script.Parent.Locale)
local L = Locale.t

local function optional(name)
	local m = script.Parent.Render:FindFirstChild(name) or script.Parent.UI:FindFirstChild(name)
	if not m then
		warn("[Game] missing module " .. name)
		return nil
	end
	local ok, result = pcall(require, m)
	if not ok then
		warn("[Game] failed to load " .. name .. ": " .. tostring(result))
		return nil
	end
	return result
end

local ArenaView = optional("ArenaView")
local ObjectiveView = optional("ObjectiveView")
local ChaosView = optional("ChaosView")
local ProjectileRenderer = optional("ProjectileRenderer")
local ZoneRenderer = optional("ZoneRenderer")
local Fx = optional("Fx")
local TeamRing = optional("TeamRing")
local Hud = optional("Hud")

local Game = {}
Game.__index = Game

local SCALE = Coords.SCALE
-- Fixed top-down camera: ~58° pitch, looking toward -z (Three units).
local CAMERA_OFFSET = Vector3.new(0, 23, 14)

-- Particle colors per effect kind; the last color also tints shockwaves.
local EFFECT_COLORS = {
	["carrot-shot"] = { 0xff8a1f, 0xffc46b },
	["carrot-slice"] = { 0xff8a1f, 0xffc46b },
	["broccoli-floret"] = { 0x3f8f2f, 0x9bc53d, 0xc5e1a5 },
	["broccoli-seed"] = { 0x3f8f2f, 0x9bc53d, 0xc5e1a5 },
	["tomato-burst"] = { 0xe53935, 0xb71c1c, 0xff8a80 },
	popcorn = { 0xfff3d6, 0xf3d98b },
	["popcorn-ball"] = { 0xfff3d6, 0xf3d98b },
	["et-zap"] = { 0x7cfccf, 0x4dd0e1 },
	["tractor-beam"] = { 0x7cfccf, 0x4dd0e1 },
	["pumpkin-smash"] = { 0xf57c00, 0xd35400, 0x5d7a2a, 0xffc46b },
	["worm-bite"] = { 0x4f9e30, 0x2f8f45, 0xffd23f },
	["crow-peck"] = { 0xffe07a, 0xd9902e },
	["queen-slam"] = { 0x8e44ad, 0xffe27a, 0xffc928 },
	["farmer-stomp"] = { 0x6d4c41, 0xc9a23e, 0x9e9e9e, 0xfff3d6 },
	["pepper-flame"] = { 0xff5722, 0xff9800, 0xffc928 },
	["pepper-bottle"] = { 0xd32f2f, 0xff5722, 0xff9800, 0xffc928 },
	["pepper-fire"] = { 0xff5722, 0xffc928 },
	["garlic-clove"] = { 0xf5f0e1, 0xd7ccc8, 0xc5e1a5 },
	["garlic-breath"] = { 0xc5e1a5, 0xe6ee9c },
	["onion-slash"] = { 0xf3e5f5, 0xce93d8 },
	["onion-vanish"] = { 0xe1f5fe, 0xce93d8, 0xf3e5f5 },
	["clone-bolt"] = { 0x7cfccf, 0xb388ff },
	["science-ray"] = { 0xec407a, 0xf8bbd0 },
	toast = { 0xd9a05b, 0xf3d98b, 0x8d6e63 },
	["vacuum-suck"] = { 0xcfd8dc, 0xffffff },
	["vacuum-turbo"] = { 0xcfd8dc, 0xffb300, 0xffffff },
	["turret-summon"] = { 0xb0bec5, 0xffffff, 0xd9a05b },
	["turret-pop"] = { 0x5d4037, 0xd9a05b, 0xff9800 },
	["shrink-beam"] = { 0xec407a, 0xf8bbd0, 0xffffff },
	["clone-summon"] = { 0x7cfccf, 0xb2ebf2, 0xffffff },
	["clone-pop"] = { 0x7cfccf, 0xb388ff, 0xffffff },
	["hay-bale"] = { 0xe6c15a, 0xf3d98b, 0xb8902e },
	["hay-roll"] = { 0xe6c15a, 0xf3d98b, 0xb8902e, 0x8d6e63 },
	["water-jet"] = { 0x4fc3f7, 0xe1f5fe, 0x81d4fa },
	["sprinkler-head"] = { 0x4fc3f7, 0xe1f5fe, 0x8d6e63 },
	["sprinkler-rain"] = { 0x4fc3f7, 0x81d4fa },
	["seed-mine"] = { 0x6d4c41, 0x7cb342, 0xff8a1f, 0xffc46b },
	["harvester-reel"] = { 0xffc928, 0xe6c15a },
	["harvester-sweep"] = { 0xe6c15a, 0xf3d98b, 0xb8902e, 0xffc928 },
	generic = { 0xeeeeee },
}

-- Drops dripping off a soaked hero, made the first time it gets wet. The TS draws 6 cones in one
-- InstancedMesh in the hero's group; here 6 thin cylinders (one Part each) in the same group.
local SOAK_DROPS = 6

local CHAOS_TEXT = {
	["pumpkin-rain"] = "CHUVA DE ABÓBORAS!",
	["farmer-stomp"] = "LÁ VEM O FAZENDEIRO!",
}

local function v3(x, y, z)
	return Vector3.new(x, y, z)
end

local function safe(fn, ...)
	local ok, err = pcall(fn, ...)
	if not ok then
		warn("[Game] " .. tostring(err))
	end
end

-- opts: { App, world, playerId, viewerTeam, names, botSeats, looks, roomCode, roomBotLevel,
--         roomEqualLevels, onSwitchTeam, onEmote, modeIntro, onPlayAgain, onMenu, pausable, onPauseChange }
function Game.new(opts)
	local self = setmetatable({}, Game)
	self.App = opts.App
	self.world = opts.world
	self.names = opts.names or {}
	self.botSeats = opts.botSeats or {}
	self.looks = opts.looks or {}
	self.playerId = opts.playerId
	self.viewerTeam = opts.viewerTeam
	self.flip = self.viewerTeam == "red"
	self.cameraOffset = CAMERA_OFFSET * Vector3.new(1, 1, if self.flip then -1 else 1)
	self.views = {}
	self.heroPositions = {}
	self.hidden = {}
	self.pullBeams = {}
	self.shieldShownAt = {}
	self.prediction = nil
	self.predictedShown = nil
	self.trauma = 0
	self.stats = if S.MatchStats and S.MatchStats.new then S.MatchStats.new() else nil

	local folder = Instance.new("Folder")
	folder.Name = "Match"
	folder.Parent = workspace
	self.folder = folder

	local camera = workspace.CurrentCamera
	camera.CameraType = Enum.CameraType.Scriptable
	self.camera = camera

	local layout = if self.world.match and S.MODES[self.world.match.mode] then S.MODES[self.world.match.mode].layout else "horta"
	if ArenaView then
		safe(function()
			self.arena = ArenaView.build(folder, self.world, layout)
		end)
	end
	if ObjectiveView then
		safe(function()
			self.objective = ObjectiveView.build(folder, self.world)
		end)
	end
	if ChaosView then
		safe(function()
			self.chaosView = ChaosView.new(folder)
		end)
	end
	if ProjectileRenderer then
		safe(function()
			self.projectiles = ProjectileRenderer.new(folder)
		end)
	end
	if ZoneRenderer then
		safe(function()
			self.zones = ZoneRenderer.new(folder)
		end)
	end
	if Fx then
		safe(function()
			self.fx = Fx.new(folder)
		end)
	end
	if Hud then
		safe(function()
			self.hud = Hud.new(self.App, {
				playerId = self.playerId,
				viewerTeam = self.viewerTeam,
				onPlayAgain = opts.onPlayAgain,
				onMenu = opts.onMenu,
				roomCode = opts.roomCode,
				roomBotLevel = opts.roomBotLevel,
				roomEqualLevels = opts.roomEqualLevels,
				onSwitchTeam = opts.onSwitchTeam,
				onEmote = opts.onEmote,
				modeIntro = opts.modeIntro,
				pauseMenu = { paused = opts.pausable == true, onOpenChange = opts.onPauseChange },
				onSuper = function()
					if self.onSuper then
						self.onSuper()
					end
				end,
			})
		end)
	end
	self:syncViews()
	local player = self:player()
	self.focus = if player then v3(player.pos.x, 0, player.pos.y) else Vector3.zero
	return self
end

function Game:player()
	return S.findHero(self.world, self.playerId)
end

function Game:hero(id)
	return S.findHero(self.world, id)
end

-- Where the local player is drawn (sim coordinates), if any.
function Game:playerSimPosition()
	local view = self.views[self.playerId]
	if view and view.shown then
		return { x = view.shown.x, y = view.shown.y }
	end
	local p = self:player()
	return p and { x = p.pos.x, y = p.pos.y }
end

-- Screen direction (x right, y down) -> sim direction for this viewer.
function Game:screenToSim(v)
	if self.flip then
		return { x = -v.x, y = -v.y }
	end
	return { x = v.x, y = v.y }
end

function Game:matchOver()
	return self.hud ~= nil and self.hud.isMatchOver ~= nil and self.hud:isMatchOver()
end

function Game:menuOpen()
	return self.hud ~= nil and self.hud:menuOpen()
end

function Game:superButton()
	return self.hud and self.hud.superButton and self.hud:superButton()
end

function Game:setPrediction(prediction)
	self.prediction = prediction
end

-- Call before the world advances, so positions interpolate from here. Interpolation starts
-- where the hero is drawn now: a snapshot arriving early (network jitter) doesn't make it jump.
function Game:snapshotPrevious()
	for _, hero in self.world.heroes do
		local view = self.views[hero.id]
		if view then
			local shown = view.shown
			if shown and hero.id ~= self.playerId and S.hypot(shown.x - hero.pos.x, shown.y - hero.pos.y) < 2.5 then
				view.prev = { x = shown.x, y = shown.y }
			else
				view.prev = { x = hero.pos.x, y = hero.pos.y }
			end
		end
	end
	if self.projectiles and self.projectiles.snapshot then
		safe(self.projectiles.snapshot, self.projectiles, self.world)
	end
	if self.objective and self.objective.snapshot then
		safe(self.objective.snapshot, self.objective, self.world)
	end
end

function Game:setWorld(world)
	-- Moving: the hero changed position since the last world (snapshots don't carry input).
	for _, hero in world.heroes do
		local old = self.views[hero.id]
		if old then
			local dx, dy = hero.pos.x - old.lastPos.x, hero.pos.y - old.lastPos.y
			old.moving = (dx * dx + dy * dy) > 0.0004
			old.lastPos = { x = hero.pos.x, y = hero.pos.y }
		end
	end
	self.world = world
	self:syncViews()
end

function Game:setLooks(looks)
	self.looks = looks
	self:syncLooks()
end

function Game:viewerSide()
	local p = self:player()
	if p then
		return p.side
	end
	return S.teamSide(self.viewerTeam)
end

function Game:freeForAll()
	return self.world.match ~= nil and S.MODES[self.world.match.mode].freeForAll == true
end

function Game:lookOf(hero)
	local id = if Models.isDecoy(hero.character) then hero.ownerId else hero.id
	return self.looks[id]
end

function Game:shownTeam(hero)
	if hero.side == S.NEUTRAL_SIDE then
		return "neutral"
	end
	if not self:freeForAll() then
		return hero.team
	end
	if hero.id == self.playerId then
		return self.viewerTeam
	end
	return if self.viewerTeam == "blue" then "red" else "blue"
end

local function makeRing(team, radius, isLocal)
	if TeamRing then
		local ok, ring = pcall(TeamRing.create or TeamRing.new or TeamRing, team, radius, isLocal)
		if ok and ring then
			return ring
		end
	end
	local color = if isLocal then G.PALETTE.healthGreen else (G.TEAM_COLORS[team] or 0xffffff)
	local node = G.part(G.ring(radius * 0.85, radius * 1.05, 16), color, { neon = true, castShadow = false })
	node.rotation.x = -math.pi / 2
	node.position.y = 0.09
	return node
end

function Game:buildModel(view, hero)
	local skin = (self:lookOf(hero) or {}).skin
	local model = Models.create(hero.character, hero.team, skin)
	local group = G.group("hero-" .. hero.id)
	if hero.side ~= S.NEUTRAL_SIDE then
		local ringTeam = hero.team
		if self:freeForAll() then
			ringTeam = if hero.id == self.playerId then self.viewerTeam elseif self.viewerTeam == "blue" then "red" else "blue"
		end
		local ring = makeRing(ringTeam, hero.radius, hero.id == self.playerId)
		if type(ring) == "table" and ring.position then
			group:add(ring)
		end
	end
	group:add(model.root)
	G.mount(group, self.folder, "Hero" .. hero.id)
	view.group = group
	view.model = model
	view.skin = skin
	view.drops = nil
end

function Game:syncViews()
	for _, hero in self.world.heroes do
		if not self.views[hero.id] then
			local view = {
				size = 1,
				prev = { x = hero.pos.x, y = hero.pos.y },
				lastPos = { x = hero.pos.x, y = hero.pos.y },
				hitTime = -math.huge,
				fireTime = -math.huge,
				moving = false,
			}
			local ok, err = pcall(self.buildModel, self, view, hero)
			if not ok then
				warn("[Game] model for " .. tostring(hero.character) .. " failed: " .. tostring(err))
				view.group = G.group()
				view.model = { root = view.group, animate = function() end }
				G.mount(view.group, self.folder)
			end
			self.views[hero.id] = view
		end
	end
	self:syncLooks()
	for id, view in self.views do
		if not self:hero(id) then
			G.destroy(view.group)
			self.views[id] = nil
			self.heroPositions[id] = nil
		end
	end
end

function Game:syncLooks()
	for id, view in self.views do
		local hero = self:hero(id)
		if hero then
			local skin = (self:lookOf(hero) or {}).skin
			if skin ~= view.skin then
				G.destroy(view.group)
				pcall(self.buildModel, self, view, hero)
			end
		end
	end
end

function Game:bump(amount)
	self.trauma = math.min(1, math.max(self.trauma, amount))
end

function Game:render(alpha, frameDt, time)
	self:syncViews()
	local world = self.world
	table.clear(self.hidden)
	local side = self:viewerSide()
	for _, hero in world.heroes do
		if S.isHiddenFrom and S.isHiddenFrom(world, hero, side) then
			self.hidden[hero.id] = true
		end
	end

	for _, hero in world.heroes do
		local view = self.views[hero.id]
		if view then
			local x = view.prev.x + (hero.pos.x - view.prev.x) * alpha
			local z = view.prev.y + (hero.pos.y - view.prev.y) * alpha
			local facing = hero.facing
			local moving = hero.dash ~= nil or view.moving
			if hero.id == self.playerId and self.prediction and hero.alive then
				local target = self.prediction.pos
				local shown = self.predictedShown
				if not shown or S.hypot(target.x - shown.x, target.y - shown.y) > 2.5 then
					self.predictedShown = { x = target.x, y = target.y }
				else
					local k = 1 - math.exp(-25 * frameDt)
					shown.x += (target.x - shown.x) * k
					shown.y += (target.y - shown.y) * k
				end
				x, z = self.predictedShown.x, self.predictedShown.y
				if hero.faceLockTicks == 0 then
					facing = self.prediction.facing
				end
				moving = hero.dash ~= nil or self.prediction.moving == true
			elseif hero.id == self.playerId then
				self.predictedShown = nil
			end
			view.shown = { x = x, y = z }
			local visible = hero.alive and not self.hidden[hero.id]
			view.group.visible = visible
			local size = if hero.alive and hero.status then hero.status.scale or 1 else 1
			if math.abs(size - view.size) < 0.005 then
				view.size = size
			else
				view.size += (size - view.size) * (1 - math.exp(-14 * frameDt))
			end
			safe(view.model.animate, {
				time = time,
				moving = moving,
				attackAge = time - view.fireTime,
				dashing = hero.dash ~= nil,
				spinning = hero.spinTicks > 0,
				form = hero.form,
				heat = hero.heat,
				dizzy = hero.dizzyTicks > 0,
				cloaked = hero.cloakTicks > 0,
			})
			local sinceHit = time - view.hitTime
			local squash = if sinceHit < 0.15 then 1 - math.sin((sinceHit / 0.15) * math.pi) * 0.25 else 1
			view.group.scale:set((2 - squash) * view.size, squash * view.size, (2 - squash) * view.size)
			if hero.alive and hero.status and hero.status.kind == "soaked" then
				self:dripDrops(view, hero.radius, time)
			elseif view.drops then
				view.drops.visible = false
			end
			local yaw = math.atan2(math.cos(facing), math.sin(facing))
			view.model.root.rotation.y = yaw
			if visible then
				G.render(view.group, CFrame.new(Coords.toWorld(x, z, 0)), SCALE)
			else
				G.render(view.group, CFrame.new(0, -10000, 0), SCALE)
			end
			self.heroPositions[hero.id] = Coords.toWorld(x, z, 0)
		end
	end

	if self.projectiles then
		local w = world
		if self.shotPrediction then
			w = table.clone(world)
			w.projectiles = self.shotPrediction:visible(world.projectiles)
		end
		safe(self.projectiles.sync, self.projectiles, w, alpha, time)
	end
	local phase = world.match and world.match.phase
	Sound.music(phase ~= "ended" and self.App.selection.music, phase == "overtime")
	if self.zones then
		safe(self.zones.sync, self.zones, world, time)
	end
	if self.arena and self.arena.update then
		safe(self.arena.update, time)
	end
	if self.objective then
		safe(self.objective.sync, self.objective, world, alpha, time, self:heroPositionsThree(), self.hidden)
	end
	if self.chaosView then
		safe(self.chaosView.sync, self.chaosView, world, alpha, time)
	end
	self:syncPullBeams()
	self:fadeBushes()
	self:updateCamera(frameDt, time)
	if self.fx then
		safe(self.fx.update, self.fx, frameDt, self.camera)
	end
	if self.hud then
		self.hud.botSeats = self.botSeats
		safe(self.hud.update, self.hud, world, self.heroPositions, self.hidden, self.names, self.camera)
	end
end

-- Drips water off a soaked hero: drops falling from its head all around it (in the hero's group).
function Game:dripDrops(view, radius, time)
	if not view.drops then
		local drops = G.group("soak-drops")
		for i = 1, SOAK_DROPS do
			drops:add(G.part(G.cylinder(0.045, 0.045, 0.22, 4), 0x4fc3f7, { transparency = 0.1, castShadow = false }))
		end
		view.group:add(drops)
		G.remount(view.group)
		view.drops = drops
	end
	view.drops.visible = true
	for idx, drop in view.drops.children do
		local i = idx - 1 -- TS index
		local angle = (i / SOAK_DROPS) * math.pi * 2 + time * 0.8
		local fall = (time * 1.6 + i * 0.37) % 1
		drop.position:set(math.cos(angle) * radius * 0.9, 2.1 - fall * 1.7, math.sin(angle) * radius * 0.9)
	end
end

-- Hero positions in Three space (units), for the objective view.
function Game:heroPositionsThree()
	local out = {}
	for id, view in self.views do
		if view.shown then
			out[id] = Vector3.new(view.shown.x, 0, view.shown.y)
		end
	end
	return out
end

function Game:syncPullBeams()
	for _, hero in self.world.heroes do
		local puller = hero.pull and self:hero(hero.pull.towardId)
		local beam = self.pullBeams[hero.id]
		local a = puller and self.views[puller.id]
		local b = self.views[hero.id]
		if not puller or not hero.alive or not a or not b or not a.shown or not b.shown then
			if beam then
				beam:Destroy()
				self.pullBeams[hero.id] = nil
			end
		else
			if not beam then
				beam = Instance.new("Part")
				beam.Anchored = true
				beam.CanCollide = false
				beam.CanQuery = false
				beam.CastShadow = false
				beam.Shape = Enum.PartType.Cylinder
				beam.Material = Enum.Material.Neon
				beam.Color = Color3.fromHex("7cfccf")
				beam.Transparency = 0.5
				beam.Parent = self.folder
				self.pullBeams[hero.id] = beam
			end
			local from = Coords.toWorld(a.shown.x, a.shown.y, 1.1)
			local to = Coords.toWorld(b.shown.x, b.shown.y, 1)
			local dir = to - from
			local len = math.max(0.05, dir.Magnitude)
			beam.Size = Vector3.new(len, 0.6 * SCALE, 0.6 * SCALE)
			local mid = from + dir / 2
			beam.CFrame = CFrame.lookAt(mid, to) * CFrame.Angles(0, math.pi / 2, 0)
		end
	end
end

function Game:fadeBushes()
	if not self.arena or not self.arena.bushes then
		return
	end
	local side = self:viewerSide()
	for _, view in self.arena.bushes do
		local bush = view.bush
		if bush then
			local inside = S.some(self.world.heroes, function(h)
				return h.alive and h.side == side and S.hypot(h.pos.x - bush.pos.x, h.pos.y - bush.pos.y) <= bush.radius
			end)
			if view.setInside then
				view:setInside(inside)
			elseif view.setOpacity then
				view.current = (view.current or 1) + ((if inside then 0.35 else 1) - (view.current or 1)) * 0.2
				view:setOpacity(view.current)
			end
		end
	end
end

function Game:updateCamera(frameDt, time)
	local player = self:player()
	local spectate
	if player and not player.alive and player.respawnTicks > 1e6 then
		spectate = S.find(self.world.heroes, function(h)
			return h.alive and not S.CHARACTERS[h.character].unit
		end)
	end
	local focusHero = spectate or player
	local view = focusHero and self.views[focusHero.id]
	local okViewport, viewport = pcall(function()
		return self.camera.ViewportSize
	end)
	if not okViewport then
		viewport = Vector2.new(1280, 720)
	end
	local aspect = if viewport.Y > 0 then viewport.X / viewport.Y else 16 / 9
	self.camera.FieldOfView = if aspect < 1 then 58 else 40
	if view and view.shown then
		local offsetLength = CAMERA_OFFSET.Magnitude
		local halfViewH = math.tan(math.rad(self.camera.FieldOfView / 2)) * offsetLength
		local halfViewW = halfViewH * aspect
		local arena = self.world.arena
		local maxX = math.max(0, arena.width / 2 + 1 - halfViewW)
		local minZ = math.min(0, -arena.height / 2 + halfViewH * 0.95)
		local maxZ = math.max(0, arena.height / 2 - halfViewH * 0.8)
		local lowZ, highZ = minZ, maxZ
		if self.flip then
			lowZ, highZ = -maxZ, -minZ
		end
		local target = v3(
			math.clamp(view.shown.x, -maxX, maxX),
			0,
			math.clamp(view.shown.y, math.min(lowZ, highZ), math.max(lowZ, highZ))
		)
		self.focus = self.focus:Lerp(target, 1 - math.exp(-8 * frameDt))
	end
	local pos = (self.focus + self.cameraOffset) * SCALE
	if self.trauma > 0 then
		local reach = self.trauma * self.trauma * 0.5 * SCALE
		pos += v3(math.sin(time * 97) * reach, math.sin(time * 131 + 1) * reach * 0.5, math.cos(time * 113) * reach)
		self.trauma = math.max(0, self.trauma - frameDt * 2.8)
	end
	self.camera.CFrame = CFrame.lookAt(pos, self.focus * SCALE + (pos - (self.focus + self.cameraOffset) * SCALE))
end

local function whole(n)
	return tostring(math.max(1, S.round(n)))
end

function Game:announceKnockout(victim, killerId)
	if S.CHARACTERS[victim.character].unit then
		return
	end
	local killer = (S.creditedHero and S.creditedHero(self.world, killerId)) or self:hero(killerId)
	local function name(hero)
		local def = S.CHARACTERS[hero.character]
		return {
			name = if hero.id == self.playerId then L("Você") else (self.names[hero.id] or L(def.displayName)),
			icon = def.icon or "",
			team = self:shownTeam(hero),
		}
	end
	local mine = victim.id == self.playerId or (killer ~= nil and killer.id == self.playerId)
	if self.hud then
		safe(self.hud.knockout, self.hud, if killer and killer.id ~= victim.id then name(killer) else nil, name(victim), mine)
	end
	if victim.id == self.playerId then
		self:bump(0.9)
	elseif killer and killer.id == self.playerId then
		self:bump(0.5)
	end
end

function Game:handleEvents(events, time)
	for _, event in events do
		safe(self.handleEvent, self, event, time)
	end
end

function Game:float(x, h, y, text, class)
	if self.fx then
		self.fx:floatingText(v3(x, h, y), text, class)
	end
end

function Game:burst(x, h, y, colors, o)
	if self.fx then
		self.fx:burst(v3(x, h, y), colors, o)
	end
end

function Game:shock(x, h, y, radius, color)
	if self.fx then
		self.fx:shockwave(v3(x, h, y), radius, color)
	end
end

function Game:flash(text, tone)
	if self.hud then
		self.hud:flash(text, tone)
	end
end

function Game:handleEvent(event, time)
	Sound.forEvent(self, event)
	if self.stats then
		self.stats:record(self.world, event)
	end
	local t = event.type
	if t == "match-end" and self.hud and self.stats then
		self.hud:setHighlights(self.stats:highlights(self.playerId), self.world, self.names)
	end
	if t == "hit" then
		local target = self:hero(event.targetId)
		local view = self.views[event.targetId]
		if not target or not view then
			return
		end
		view.hitTime = time
		self:burst(event.pos.x, 1, event.pos.y, Models.debrisColors(target.character), { count = 4, speed = 4, size = 0.12, life = 0.5 })
		self:float(event.pos.x, 2.2, event.pos.y, whole(event.amount), if event.targetId == self.playerId then "hurt" else "damage")
		if event.targetId == self.playerId then
			self:bump(0.3 + math.min(0.4, event.amount / 2500))
		elseif event.sourceId == self.playerId then
			self:bump(0.12 + math.min(0.2, event.amount / 4000))
		end
	elseif t == "emote" then
		if not S.isEmoteId(event.emote) or self.hidden[event.heroId] then
			return
		end
		if self.hud then
			self.hud:emote(event.heroId, event.emote)
		end
	elseif t == "heal" then
		self:burst(event.pos.x, 1.2, event.pos.y, { 0x6ee26e, 0xc8f7c5 }, { count = 4, speed = 3, size = 0.12, life = 0.6 })
		self:float(event.pos.x, 2.2, event.pos.y, "+" .. whole(event.amount), "heal")
	elseif t == "death" then
		local target = self:hero(event.heroId)
		if not target then
			return
		end
		self:burst(event.pos.x, 0.9, event.pos.y, Models.debrisColors(target.character), { count = 16, speed = 8, size = 0.28, life = 1.6 })
		self:float(event.pos.x, 2.4, event.pos.y, L("PLOFT!"), "ko")
		self:announceKnockout(target, event.killerId)
	elseif t == "respawn" then
		local target = self:hero(event.heroId)
		local view = self.views[event.heroId]
		if target and view then
			view.prev = { x = target.pos.x, y = target.pos.y }
		end
	elseif t == "projectile-end" then
		if event.kind == "hay-roll" then
			-- The giant roll falls apart against the wall in a burst of straw.
			self:burst(event.pos.x, 0.8, event.pos.y, EFFECT_COLORS["hay-roll"], { count = 18, speed = 8, size = 0.2, life = 0.9 })
			self:shock(event.pos.x, 0.3, event.pos.y, 1.6, 0xe6c15a)
			return
		end
		self:burst(event.pos.x, 0.8, event.pos.y, EFFECT_COLORS[event.kind] or { 0xeeeeee }, { count = 3, speed = 3, size = 0.08, life = 0.35 })
	elseif t == "mine-planted" then
		-- A puff of soil where the seed buries itself.
		self:burst(event.pos.x, 0.2, event.pos.y, { 0x6d4c41, 0x8d6e63 }, { count = 4, speed = 2.5, size = 0.1, life = 0.4 })
	elseif t == "chaos-warning" then
		self:flash(L(CHAOS_TEXT[event.kind] or "CAOS!"), "bad")
	elseif t == "jungle-reward" then
		local hero = self:hero(event.heroId)
		if event.reward == "blessing" then
			local ours = event.team == self.viewerTeam
			self:flash(if ours then L("BÊNÇÃO DO REI!") else L("BÊNÇÃO PRO OUTRO TIME…"), if ours then "good" else "bad")
		elseif hero then
			self:float(hero.pos.x, 2.4, hero.pos.y, L("+ADUBO"), "super")
		end
	elseif t == "explosion" then
		local colors = EFFECT_COLORS[event.kind] or { 0xff8a1f, 0xffc46b }
		self:shock(event.pos.x, 0.4, event.pos.y, event.radius, colors[#colors])
		local chaos = event.kind == "pumpkin-smash" or event.kind == "farmer-stomp"
		local big = event.kind == "broccoli-seed"
			or event.kind == "tomato-burst"
			or event.kind == "pepper-bottle"
			or event.kind == "harvester-sweep"
			or chaos
		self:burst(event.pos.x, 0.4, event.pos.y, colors, {
			count = if big then 18 else 7,
			speed = if big then 9 else 6,
			size = if big then 0.22 else 0.16,
			life = 0.8,
		})
		if event.kind == "farmer-stomp" then
			self:shock(event.pos.x, 0.4, event.pos.y, event.radius * 1.4, colors[1])
		end
		local away = S.hypot(event.pos.x - self.focus.X, event.pos.y - self.focus.Z)
		if away < 9 then
			self:bump((if big then 0.5 else 0.2) * (1 - away / 9))
		end
		local word = if event.kind == "tomato-burst"
			then "SPLASH!"
			elseif event.kind == "pumpkin-smash" then "PLOC!"
			elseif event.kind == "farmer-stomp" then "PISÃO!"
			elseif event.kind == "harvester-sweep" then "PALHA!"
			elseif event.kind == "sprinkler-head" then "CHUVA!"
			else nil
		if word then
			self:float(event.pos.x, 2.4, event.pos.y, L(word), "ko")
		end
	elseif t == "melee" then
		if self.fx then
			self.fx:slash(v3(event.pos.x, 0, event.pos.y), event.angle, event.range, event.arc, if event.kind == "tomato-headbutt" then 0xffab91 elseif event.kind == "harvester-reel" then 0xffc928 else 0xeceff1)
		end
	elseif t == "overheat" then
		self:shock(event.pos.x, 0.8, event.pos.y, event.radius, 0xffe082)
		self:burst(event.pos.x, 0.8, event.pos.y, { 0xfff3d6, 0xf3d98b, 0xffc928 }, { count = 20, speed = 9, size = 0.18, life = 1.1 })
		self:float(event.pos.x, 2.6, event.pos.y, L("POP!"), "super")
	elseif t == "pulled" then
		local target = self:hero(event.targetId)
		if not target then
			return
		end
		local source = self:hero(event.sourceId)
		local ally = source ~= nil and target.side == source.side
		self:float(target.pos.x, 2.4, target.pos.y, if ally then L("OPS!") else L("ABDUZIDO!"), "super")
	elseif t == "fire" then
		local view = self.views[event.heroId]
		if view then
			view.fireTime = time
		end
		if event.ability ~= "super" then
			return
		end
		local hero = self:hero(event.heroId)
		if not hero or self.hidden[hero.id] then
			return
		end
		self:float(hero.pos.x, 2.6, hero.pos.y, L("SUPER!"), "super")
	elseif t == "goal" then
		local color = if event.team == "blue" then 0x3d8bff else 0xff4d4d
		self:shock(event.pos.x, 1.5, event.pos.y, 4, color)
		self:burst(event.pos.x, 1.5, event.pos.y, { 0x9ccc65, 0x2e7d32, 0xff5252, 0xfff3d6 }, { count = 26, speed = 10, size = 0.22, life = 1.4 })
		local ours = event.team == self.viewerTeam
		self:flash(if ours then L("GOOOL!") else L("GOL DELES…"), if ours then "good" else "bad")
	elseif t == "potato-new" then
		local hero = self:hero(event.heroId)
		if hero then
			self:float(hero.pos.x, 2.8, hero.pos.y, if event.heroId == self.playerId then L("BATATA EM VOCÊ!") else L("BATATA!"), "super")
		end
	elseif t == "potato-pass" then
		local hero = self:hero(event.toId)
		if hero then
			self:float(hero.pos.x, 2.8, hero.pos.y, if event.toId == self.playerId then L("TOMA A BATATA!") else L("PASSOU!"), "super")
		end
	elseif t == "potato-boom" then
		self:shock(event.pos.x, 0.8, event.pos.y, 3, 0xffb300)
		self:burst(event.pos.x, 0.8, event.pos.y, { 0xd9a441, 0xf3d98b, 0xff5722, 0x6d4c30 }, { count = 28, speed = 11, size = 0.26, life = 1.4 })
		self:float(event.pos.x, 3, event.pos.y, L("BATATA FRITA!"), "ko")
		local ours = event.team == self.viewerTeam
		self:flash(if ours and not self:freeForAll() then L("BOOM! (seu time)") else L("BOOM!"), if ours then "bad" else "good")
	elseif t == "shielded" then
		local last = self.shieldShownAt[event.targetId] or -math.huge
		if time - last < 0.5 then
			return
		end
		self.shieldShownAt[event.targetId] = time
		self:float(event.pos.x, 3.5, event.pos.y, L("PROTEGIDA!"), "damage")
	elseif t == "deliver" then
		self:float(event.pos.x, 2.2, event.pos.y, L("+{n} ADUBO", { n = event.count }), if event.team == self.viewerTeam then "super" else "damage")
		self:burst(event.pos.x, 2.2, event.pos.y, { 0x6d4c30, 0x9c7449, 0x4caf50 }, { count = 10, speed = 5, size = 0.16, life = 0.9 })
	elseif t == "drop" then
		self:float(event.pos.x, 2.2, event.pos.y, L("-{n} sacos", { n = event.count }), "damage")
	end
end

function Game:holdEndActions()
	if self.hud then
		self.hud:holdEndActions()
	end
end

function Game:releaseEndActions()
	if self.hud then
		self.hud:releaseEndActions()
	end
end

function Game:destroy()
	Sound.music(false)
	for _, part in { "projectiles", "zones", "chaosView", "objective", "fx", "hud" } do
		local obj = self[part]
		if obj and obj.destroy then
			safe(obj.destroy, obj)
		end
	end
	if self.arena and self.arena.destroy then
		safe(self.arena.destroy)
	end
	for _, view in self.views do
		G.destroy(view.group)
	end
	self.folder:Destroy()
end

return Game
