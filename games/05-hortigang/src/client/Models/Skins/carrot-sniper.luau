--!nocheck
-- Port of packages/client/src/models/skins/carrot-sniper.ts
-- Skins of the Cenoura Sniper. Colors and part names come from Models/carrot-sniper.luau.
-- The body is an upside-down cone: tip at y 0.78, widest (radius 0.42) at y 2.05.

-- Colors of the original model.
local ORANGE = 0xff8a1f -- PALETTE.carrot500
local ORANGE_DARK = 0xd96a0a
local BANDANA = 0xd32f2f
local GLOVE = 0x8d5a3b
local BOOT = 0x5d4037
local GUN = 0x6b7682
local GUN_DARK = 0x3a3f45
local MUZZLE = 0x3d8bff -- PALETTE.teamBlue

local BLACK = 0x1a1a1a -- PALETTE.outline
local WHITE = 0xffffff
local GOLD = 0xffb300 -- PALETTE.superGold

-- Radius of the body at height y.
local function radiusAt(y)
	return (0.42 * (y - 0.78)) / (2.05 - 0.78)
end

-- Open-ended partial CylinderGeometry(rt, rb, h, segments, 1, true, thetaStart, thetaLength):
-- Scene3 has no open/partial cylinders, so the shell is built from thin panels.
-- Three's theta 0 points to +Z and grows toward +X.
local function openShell(G, rt, rb, h, segments, thetaStart, thetaLength, color)
	local g = G.group()
	local rm = (rt + rb) / 2
	local slant = math.sqrt(h * h + (rt - rb) * (rt - rb))
	local tilt = math.atan2(rt - rb, h)
	local width = thetaLength * rm / segments * 1.08
	for i = 0, segments - 1 do
		local theta = thetaStart + (i + 0.5) / segments * thetaLength
		local pivot = G.group()
		pivot.rotation.y = theta
		local panel = G.part(G.box(width, slant, 0.02), color, { flat = true })
		panel.position.z = rm
		panel.rotation.x = tilt
		pivot:add(panel)
		g:add(pivot)
	end
	return g
end

return {
	-- Purple carrot (they exist): same carrot, another crop.
	["carrot-purple"] = {
		recolor = { [ORANGE] = 0x8e44ad, [ORANGE_DARK] = 0x5e2a7e, [BANDANA] = 0xffc928 },
	},

	-- Pirate: eye patch, black bandana with a skull, wooden blunderbuss with a golden mouth, a parrot on the shoulder.
	["carrot-pirate"] = {
		recolor = { [BANDANA] = 0x2b2b2b, [GUN] = 0x8d5a3b, [GUN_DARK] = 0x5d4037, [MUZZLE] = GOLD },
		hide = { "eye-right", "brow" },
		extras = function(rig, G, _P)
			local torso = rig.node("torso")
			-- Eye patch and its strap.
			local patch = G.part(G.cylinder(0.11, 0.11, 0.04, 10), BLACK)
			patch.rotation.x = math.pi / 2
			patch.position:set(0.15, 1.7, radiusAt(1.7) + 0.01)
			local strap = G.part(G.torus(radiusAt(1.74) + 0.012, 0.014, 4, 16), BLACK)
			strap.rotation:set(math.pi / 2, 0.22, 0)
			strap.position.y = 1.74
			-- Skull on the bandana.
			local skull = G.part(G.sphere(0.06), WHITE)
			skull.position:set(-0.02, 1.95, radiusAt(1.95) + 0.03)
			skull.scale:set(1, 1.1, 0.5)
			-- Golden earring.
			local earring = G.part(G.torus(0.05, 0.014, 5, 10), GOLD)
			earring.position:set(-radiusAt(1.6) - 0.02, 1.58, 0)
			earring.rotation.y = math.pi / 2
			-- Parrot on the shoulder.
			local parrot = G.group()
			parrot.position:set(-radiusAt(1.86) - 0.02, 1.98, -0.05)
			local birdBody = G.part(G.sphere(0.1), 0x43a047, { flat = true })
			birdBody.scale:set(0.9, 1.3, 0.9)
			local birdHead = G.part(G.sphere(0.075), 0x66bb6a, { flat = true })
			birdHead.position:set(0, 0.15, 0.03)
			local beak = G.part(G.cone(0.035, 0.09, 5), 0xffc928)
			beak.rotation.x = math.pi / 2 + 0.5
			beak.position:set(0, 0.13, 0.11)
			local tail = G.part(G.box(0.05, 0.2, 0.03), 0xef5350)
			tail.position:set(0, -0.14, -0.07)
			tail.rotation.x = -0.5
			local birdEye = G.part(G.sphere(0.018), BLACK)
			birdEye.position:set(0.04, 0.17, 0.08)
			parrot:add(birdBody, birdHead, beak, tail, birdEye)
			parrot.rotation.z = 0.25
			torso:add(patch, strap, skull, earring, parrot)
		end,
	},

	-- Secret agent: black suit and tie, sunglasses, silenced rifle.
	["carrot-agent"] = {
		recolor = {
			[ORANGE_DARK] = 0x23262b,
			[BANDANA] = 0x23262b,
			[GLOVE] = 0xf5f5f5,
			[BOOT] = 0x15171a,
			[GUN] = 0x2b2f35,
			[GUN_DARK] = 0x15171a,
			[MUZZLE] = 0x9aa4ad,
		},
		extras = function(rig, G, _P)
			local torso = rig.node("torso")
			-- Jacket: a sleeve around the lower half of the body, open at the front for shirt and tie.
			local top = 1.5
			local bottom = 0.98
			local jacket = openShell(G, radiusAt(top) + 0.035, radiusAt(bottom) + 0.035, top - bottom, 12, 0.45, math.pi * 2 - 0.9, 0x23262b)
			jacket.position.y = (top + bottom) / 2
			local shirt = G.part(G.cylinder(radiusAt(top) + 0.02, radiusAt(bottom) + 0.02, top - bottom, 10), WHITE)
			shirt.position.y = (top + bottom) / 2
			local tie = G.part(G.box(0.07, 0.36, 0.03), 0xc62828)
			tie.position:set(0, 1.26, radiusAt(1.26) + 0.045)
			tie.rotation.x = -0.32
			local knot = G.part(G.box(0.09, 0.07, 0.04), 0xc62828)
			knot.position:set(0, 1.46, radiusAt(1.46) + 0.04)
			-- Sunglasses over both eyes.
			local glasses = G.group()
			glasses.position:set(0.01, 1.72, radiusAt(1.72) + 0.1)
			local lensLeft = G.part(G.box(0.25, 0.15, 0.04), BLACK, { flat = true })
			lensLeft.position.x = -0.14
			local lensRight = G.part(G.box(0.22, 0.13, 0.04), BLACK, { flat = true })
			lensRight.position.x = 0.14
			local bridge = G.part(G.box(0.1, 0.03, 0.03), BLACK)
			bridge.position.y = 0.03
			local shine = G.part(G.box(0.06, 0.02, 0.045), WHITE)
			shine.position:set(-0.19, 0.04, 0)
			shine.rotation.z = 0.5
			glasses:add(lensLeft, lensRight, bridge, shine)
			glasses.rotation.z = -0.04
			-- Earpiece wire.
			local earpiece = G.part(G.torus(0.05, 0.012, 4, 8, math.pi), WHITE)
			earpiece.position:set(radiusAt(1.75) + 0.01, 1.72, -0.05)
			earpiece.rotation.y = math.pi / 2
			torso:add(shirt, jacket, tie, knot, glasses, earpiece)
			-- Silencer on the rifle.
			local silencer = G.part(G.cylinder(0.065, 0.065, 0.3, 8), 0x15171a)
			silencer.rotation.x = math.pi / 2
			silencer.position.z = 1.55
			rig.node("weapon"):add(silencer)
		end,
	},
}
