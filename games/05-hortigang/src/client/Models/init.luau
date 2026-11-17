--!nocheck
-- Port of packages/client/src/models/index.ts and models/skins/index.ts: the model registry.
--
--   local Models = require(Client.Models)
--   local model = Models.create(kind, team, skinId)   -- { root, animate(state) }
--   Models.debrisColors(kind) -> { hex... }
--   Models.isDecoy(kind), Models.hasSkinLook(skinId), Models.hasRealModel(kind), Models.idleState(time)
--
-- Character models are the ModuleScripts named after their id next to this one (each returns a
-- factory called as `factory(G, P)`); skins are Skins/<character>.luau (each returns
-- { [skinId] = { recolor, hide, extras(rig, G, P) } }). A missing or broken model falls back to the
-- capsule placeholder, a missing skin file to the original look.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local G = require(script.Parent.Render.Scene3)
local P = require(script.parts)(G)
local S = require(ReplicatedStorage.Shared.Sim)

local placeholder = require(script.placeholder)
local units = require(script.units)
local UNIT_MODELS = units(G, P)

local Models = {}

-- Character ids in the order of the TS registry (models and skins are merged in this order).
local CHARACTER_IDS = {
	"carrot-sniper",
	"broccoli-tank",
	"tomato-kamikaze",
	"corn-popper",
	"et-abductor",
	"blender-bot",
	"pepper-flamer",
	"garlic-healer",
	"onion-ninja",
	"et-cloner",
	"et-scientist",
	"toaster-bot",
	"vacuum-bot",
	"baler-bot",
	"sprinkler-bot",
	"harvester-bot",
	"seeder-bot",
}

local function loadModule(parent, name)
	local module = parent and parent:FindFirstChild(name)
	if not module then
		return nil
	end
	local ok, result = pcall(require, module)
	if not ok then
		warn(`[Models] failed to load {module:GetFullName()}: {result}`)
		return nil
	end
	return result
end

-- Register each finished character model here. Missing ones fall back to a placeholder.
local MODELS = {}
for _, id in CHARACTER_IDS do
	MODELS[id] = loadModule(script, id)
end

-- Colors of the chunks a character breaks into when hit or defeated.
local DEBRIS = {
	["carrot-sniper"] = { 0xff8a1f, 0xd96a0a, 0x4caf50 },
	["broccoli-tank"] = { 0x3f8f2f, 0x9bc53d, 0x2e6b22 },
	["tomato-kamikaze"] = { 0xe53935, 0xb71c1c, 0x4caf50 },
	["corn-popper"] = { 0xffc928, 0xfff3d6, 0x7cb342 },
	["et-abductor"] = { 0x5fd3a6, 0x78909c, 0x7cfccf },
	["blender-bot"] = { 0x8d6e63, 0xb0bec5, 0xe5737a },
	["pepper-flamer"] = { 0xd32f2f, 0xff5722, 0x4caf50 },
	["garlic-healer"] = { 0xf5f0e1, 0xd7ccc8, 0xb39ddb },
	["onion-ninja"] = { 0xce93d8, 0xf3e5f5, 0x37474f },
	["et-cloner"] = { 0x5fd3a6, 0x7e57c2, 0xb2ebf2 },
	["et-scientist"] = { 0x5fd3a6, 0xfafafa, 0xec407a },
	["toaster-bot"] = { 0xb0bec5, 0xd9a05b, 0x8d6e63 },
	["vacuum-bot"] = { 0x607d8b, 0xb0bec5, 0xffb300 },
	["baler-bot"] = { 0xb8432f, 0xe8c35a, 0xb0bec5 },
	["sprinkler-bot"] = { 0x2ec4d6, 0xb0bec5, 0xd4a73a },
	["harvester-bot"] = { 0xf2c12e, 0xb0bec5, 0x2f3437 },
	["seeder-bot"] = { 0xff8a1f, 0xd9b26a, 0x9c6b43 },
}

-- Decoys are drawn as the character they copy (with its skin).
local DECOY_OF = { ["et-clone"] = "et-cloner" }

-- Skin looks of every character (skins/index.ts LOOKS), merged in registry order.
local LOOKS = {}
do
	local skins = script:FindFirstChild("Skins")
	for _, id in CHARACTER_IDS do
		local looks = loadModule(skins, id)
		if type(looks) == "table" then
			for skinId, look in looks do
				LOOKS[skinId] = look
			end
		end
	end
end

local function isUnit(id)
	if S.isUnit then
		return S.isUnit(id)
	end
	return UNIT_MODELS[id] ~= nil
end

local function factionOf(id)
	local stats = S.CHARACTERS and S.CHARACTERS[id]
	return stats and stats.faction or "veggie"
end

-- Whether this skin has a look yet (a skin in the catalog without one shows the original model).
function Models.hasSkinLook(skinId)
	return skinId ~= nil and LOOKS[skinId] ~= nil
end

-- Applies `skinId` to a model just created for its character (before anything else is added to it).
local function applySkin(model, skinId)
	local def = S.SKINS and S.SKINS[skinId]
	if not def or model.root.name ~= def.character then
		return
	end
	model.root.userData.skin = skinId
	local look = LOOKS[skinId]
	if not look then
		return
	end
	if look.recolor then
		G.recolor(model.root, look.recolor)
	end
	for _, name in look.hide or {} do
		local node = model.root:getObjectByName(name)
		if node then
			node.visible = false
		end
	end
	if look.extras then
		local root = model.root
		local rig = {
			root = root,
			node = function(name)
				return root:getObjectByName(name) or root
			end,
		}
		local ok, err = pcall(look.extras, rig, G, P)
		if not ok then
			warn(`[Models] skin {skinId} extras failed: {err}`)
		end
	end
end

-- Model for any hero or Colheita unit. Units use `team` for their colors; characters may wear a skin.
function Models.create(kind, team, skinId)
	team = team or "blue"
	local id = DECOY_OF[kind] or kind
	if isUnit(id) and UNIT_MODELS[id] then
		return UNIT_MODELS[id](team)
	end
	local factory = MODELS[id]
	local model
	if factory then
		local ok, result = pcall(factory, G, P)
		if ok and type(result) == "table" and result.root then
			model = result
		else
			warn(`[Models] failed to build {id}: {result}`)
		end
	end
	if not model then
		model = placeholder(G, P, factionOf(id))
	end
	if skinId then
		applySkin(model, skinId)
	end
	return model
end

function Models.hasRealModel(kind)
	return isUnit(kind) or MODELS[kind] ~= nil
end

-- Whether this unit is a decoy: drawn, named and dressed as its owner.
function Models.isDecoy(kind)
	return DECOY_OF[kind] ~= nil
end

function Models.debrisColors(kind)
	local id = DECOY_OF[kind] or kind
	if isUnit(id) and units.UNIT_DEBRIS[id] then
		return units.UNIT_DEBRIS[id]
	end
	return DEBRIS[id] or { placeholder.FACTION_COLORS[factionOf(id)], 0x333333 }
end

-- types.ts idleState: the resting animation state at `time`.
function Models.idleState(time)
	return {
		time = time or 0,
		moving = false,
		attackAge = math.huge,
		dashing = false,
		spinning = false,
		form = "normal",
		heat = 0,
		dizzy = false,
		cloaked = false,
	}
end

return Models
