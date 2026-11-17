--!nocheck
-- Port of packages/client/src/models/skins/et-cloner.ts
-- Skins of the ET Clonador. Colors and part names come from Models/et-cloner.luau.
-- 'torso' starts at the hips: the lab coat goes from CLONER_COAT.bottom to CLONER_COAT.top
-- (`clonerCoatRadius`), the shoulders are at 0.46 and the neck above. 'head' is centered a little
-- below the middle of the skull (CLONER_SKULL: a wide egg), with the pointed jaw down to -0.56; the
-- quiff and the twin antennae are on top, which is where hats sit, so skins leave it alone.
-- 'tank-float' bobs inside the glass of the tank ('mini-clone' is what floats there).
-- His decoy wears the same skin, so nothing here may tell the original from the copy.

-- Colors of the original model (CLONER_COLORS).
local C = {
	head = 0x5fd3a6,
	lid = 0x4fc497,
	neck = 0x58c99d,
	leg = 0x55c59a,
	crest = 0x3fae86,
	glow = 0x7cfccf, -- PALETTE.alienMint
	eye = 0x2a1b3d,
	eyeShine = 0xb39ddb,
	mouth = 0x1f5c4a,
	tooth = 0xffffff,
	coat = 0xf4f7f5,
	collar = 0xdde6e2,
	shirt = 0x8e6cc4,
	button = 0x5e35b1,
	glove = 0x7e57c2,
	boot = 0x6a48ad,
	gun = 0xcfd8dc,
	gunDark = 0x607d8b,
	muzzle = 0x4dd0e1,
	vial = 0x69f0ae,
	tankCap = 0x78909c,
	tankMount = 0x546e7a,
	glass = 0x1fb57c,
	glassShine = 0xe8fff6,
	bubble = 0xd5fff0,
	mini = 0xa5f7d2,
	miniEye = 0x2a1b3e,
}

local GOLD = 0xffb300 -- PALETTE.superGold
local BLACK = 0x1a1a1a -- PALETTE.outline
local TURN = math.pi * 2

-- Copies of the model's measures.
local CLONER_COAT = { bottom = -0.06, top = 0.58, radiusBottom = 0.36, radiusTop = 0.2 }
local CLONER_SKULL = { x = 0.52, y = 0.42, z = 0.46, lift = 0.08 }
local function clonerCoatRadius(y)
	local t = (y - CLONER_COAT.bottom) / (CLONER_COAT.top - CLONER_COAT.bottom)
	return CLONER_COAT.radiusBottom + (CLONER_COAT.radiusTop - CLONER_COAT.radiusBottom) * math.min(1, math.max(0, t))
end

-- A number from 0 to 1 that looks random but is always the same for the same `i`.
local function scatter(i)
	local x = math.sin(i * 12.9898) * 43758.5453
	return x - math.floor(x)
end

-- A faceted lump of wool (an icosahedron in three.js: a ball here), as a geometry.
local function lump(G, x, y, z, radius, _seed)
	return G.icosahedron(radius):translate(x, y, z)
end

-- A ring of wool lumps around the Y axis: `from`..`to` are azimuths (0 = front, positive toward +X).
local function woolRing(G, y, radius, count, size, seed, from, to)
	from = from or 0
	to = to or TURN
	local whole = to - from >= TURN - 0.001
	local out = {}
	for i = 0, count - 1 do
		local azimuth = from + ((to - from) * (i + (if whole then scatter(seed + i) * 0.3 else 0))) / (if whole then count else count - 1)
		local r = radius * (0.96 + scatter(seed + i + 0.2) * 0.1)
		table.insert(
			out,
			lump(
				G,
				math.sin(azimuth) * r,
				y + (scatter(seed + i + 0.7) - 0.5) * 0.05,
				math.cos(azimuth) * r,
				size * (0.9 + scatter(seed + i + 0.4) * 0.25),
				seed + i
			)
		)
	end
	return out
end

-- The Hologram's look: see-through glowing green-cyan ({color, opacity}).
local HOLO = { dark = 0x0b5d63, deep = 0x13a59c, body = 0x2fe0c2, light = 0x86f7e2, bright = 0xeafffb }
local HOLO_LOOK = {
	dark = { HOLO.dark, 0.85 },
	deep = { HOLO.deep, 0.8 },
	body = { HOLO.body, 0.74 },
	light = { HOLO.light, 0.78 },
	bright = { HOLO.bright, 0.95 },
	glass = { HOLO.body, 0.22 },
	ring = { HOLO.bright, 0.85 },
	sheet = { HOLO.light, 0.14 },
}

-- Parts that glow in the original glow in the hologram too.
local GLOWING = {
	[C.glow] = true,
	[C.muzzle] = true,
	[C.vial] = true,
	[C.eyeShine] = true,
	[C.tooth] = true,
	[C.glassShine] = true,
	[C.bubble] = true,
}

-- How light a color is, 0 to 1.
local function lightness(hex)
	local r = bit32.band(bit32.rshift(hex, 16), 255)
	local g = bit32.band(bit32.rshift(hex, 8), 255)
	local b = bit32.band(hex, 255)
	return (0.3 * r + 0.59 * g + 0.11 * b) / 255
end

-- Paints a part with one of the hologram's looks (before the model is mounted: Neon and see-through).
local function holoPaint(node, look)
	local options = table.clone(node.options or {})
	options.neon = true
	options.glass = nil
	options.castShadow = false
	node.options = options
	node:setColor(look[1])
	node:setTransparency(1 - look[2])
end

return {
	-- Evil twin: the clone that went wrong (or the original?). Dark purple skin, red eyes, black
	-- coat, toxic green in the tank, and the goatee every evil twin has.
	["cloner-evil"] = {
		recolor = {
			[C.head] = 0x6a468c,
			[C.lid] = 0x533470,
			[C.neck] = 0x5f3f80,
			[C.leg] = 0x593a78,
			[C.crest] = 0x3d2456,
			[C.glow] = 0xb2ff59,
			[C.eye] = 0xe53935,
			[C.eyeShine] = 0xffccbc,
			[C.mouth] = 0x1d0f2b,
			[C.coat] = 0x29252e,
			[C.collar] = 0x3d3745,
			[C.shirt] = 0x8e1b2a,
			[C.button] = 0xb2ff59,
			[C.glove] = 0x17141b,
			[C.boot] = 0x1c1921,
			[C.gun] = 0x514a5e,
			[C.gunDark] = 0x25212c,
			[C.muzzle] = 0xb2ff59,
			[C.vial] = 0x9be83d,
			[C.tankCap] = 0x3b3544,
			[C.tankMount] = 0x15121a,
			[C.glass] = 0x7fbf2a,
			[C.bubble] = 0xe6ff9c,
			[C.mini] = 0x9a78bd,
			[C.miniEye] = 0xe53936,
		},
		extras = function(rig, G, P)
			local goatee = G.part(G.cone(0.085, 0.24, 5), 0x17141b, { flat = true })
			goatee.position:set(0, -0.6, 0.2)
			goatee.rotation.x = math.pi - 0.35
			rig.node("head"):add(goatee)
		end,
	},

	-- The cloned sheep (the famous one): a woolly costume over the coat, a ruff with a golden bell,
	-- sheep ears at the sides of the head, black hooves, and the clone in the tank is a little sheep.
	["cloner-sheep"] = {
		recolor = {
			[C.coat] = 0xfaf6ea,
			[C.glove] = 0x3b3531,
			[C.boot] = 0x2f2a27,
			[C.leg] = 0x4a433e,
			[C.tankMount] = 0x8d6e63,
		},
		hide = { "collar", "coat-front", "strap", "mini-clone" },
		extras = function(rig, G, P)
			local WOOL = 0xfaf6ea
			local EAR = 0xefe0c8
			local EAR_INSIDE = 0xf4a6a0
			local FACE = 0x4a433e
			local function wool(geometries)
				return G.part(G.merge(table.unpack(geometries)), WOOL, { flat = true })
			end
			local function concat(...)
				local out = {}
				for _, list in { ... } do
					for _, g in list do
						table.insert(out, g)
					end
				end
				return out
			end

			-- Fleece: rings of lumps over the coat.
			local torso = rig.node("torso")
			local fleece = wool(concat(
				woolRing(G, 0.0, clonerCoatRadius(0.0) * 0.92, 8, 0.17, 1),
				woolRing(G, 0.21, clonerCoatRadius(0.21) * 0.92, 7, 0.16, 20),
				woolRing(G, 0.41, clonerCoatRadius(0.41) * 0.9, 6, 0.14, 40)
			))
			-- Ruff around the neck, and a tail.
			local ruff = wool(woolRing(G, 0, 0.19, 7, 0.12, 60))
			ruff.position.y = 0.6
			local tail = wool({ lump(G, 0, 0, 0, 0.13, 80) })
			tail.position:set(0.12, 0.0, -clonerCoatRadius(0) - 0.12)
			local bell = G.part(G.sphere(0.075), GOLD, { flat = true })
			bell.position:set(0.02, 0.5, 0.27)
			local slit = G.part(G.box(0.09, 0.02, 0.03), BLACK)
			slit.position:set(0.02, 0.47, 0.335)
			torso:add(fleece, ruff, tail, bell, slit)

			-- Woolly cuffs at the wrists.
			local cuffRight = wool({ lump(G, 0, 0, 0, 0.12, 90) })
			cuffRight.position:set(0.13, -0.2, 0.28)
			rig.node("arm-right"):add(cuffRight)
			local cuffLeft = wool({ lump(G, 0, 0, 0, 0.12, 91) })
			cuffLeft.position:set(-0.17, -0.34, 0.07)
			rig.node("arm-left"):add(cuffLeft)

			-- Sheep ears sticking out of the sides of the head, drooping.
			local head = rig.node("head")
			for _, side in { -1, 1 } do
				local ear = G.group()
				ear.position:set(side * (CLONER_SKULL.x - 0.04), 0.06, -0.02)
				ear.rotation.z = side * -0.45
				local outer = G.part(G.sphere(0.15):scale(1.7, 0.55, 0.9):translate(side * 0.2, 0, 0), EAR, { flat = true })
				local inner = G.part(G.sphere(0.1):scale(1.6, 0.4, 0.5):translate(side * 0.21, 0.0, 0.1), EAR_INSIDE, { flat = true })
				ear:add(outer, inner)
				head:add(ear)
			end

			-- The clone in the tank is a little sheep.
			local sheep = G.group()
			local faceGeos = { G.sphere(0.085):scale(0.85, 1, 1.1):translate(0, 0.04, 0.14) }
			for _, side in { -1, 1 } do
				table.insert(faceGeos, G.sphere(0.05):scale(1.5, 0.45, 0.8):translate(side * 0.11, 0.07, 0.11))
			end
			for _, side in { -1, 1 } do
				for _, e in { -1, 1 } do
					table.insert(faceGeos, G.cylinder(0.022, 0.022, 0.12, 4):translate(side * 0.07, -0.17, e * 0.06 - 0.03))
				end
			end
			sheep:add(
				G.part(
					G.merge(lump(G, 0, 0, -0.03, 0.15, 130), lump(G, 0, 0.09, -0.08, 0.1, 131), lump(G, 0, 0.14, 0.08, 0.07, 132)),
					WOOL,
					{ flat = true }
				),
				G.part(G.merge(table.unpack(faceGeos)), FACE, { flat = true }),
				G.part(G.merge(G.sphere(0.02):translate(-0.035, 0.06, 0.225), G.sphere(0.02):translate(0.035, 0.06, 0.225)), 0xffffff)
			)
			rig.node("tank-float"):add(sheep)
			-- Clearer liquid, so the white wool shows.
			rig.node("tank-glass"):setTransparency(1 - 0.3)
		end,
	},

	-- Hologram: all of him is a projection. Every part gets the skin's own see-through glowing look
	-- in green-cyan, and a scan ring sweeps up and down (on the model's 'scan' group).
	-- (The three.js scan-line stripes and the soft glow of the outline have no Scene3 equivalent.)
	["cloner-hologram"] = {
		extras = function(rig, G, P)
			local root = rig.root or rig.node("__root__")
			root:traverse(function(node)
				if not node.geometry then
					return
				end
				if node.name == "tank-glass" then
					holoPaint(node, HOLO_LOOK.glass)
					return
				end
				local hex = node.color or 0xffffff
				local light = lightness(hex)
				local look = if GLOWING[hex]
					then HOLO_LOOK.bright
					elseif light < 0.22 then HOLO_LOOK.dark
					elseif light < 0.5 then HOLO_LOOK.deep
					elseif light > 0.88 then HOLO_LOOK.light
					else HOLO_LOOK.body
				holoPaint(node, look)
			end)
			local ringPart = G.part(G.torus(0.66, 0.022, 5, 28):rotateX(math.pi / 2), HOLO_LOOK.ring[1], {
				neon = true,
				transparency = 1 - HOLO_LOOK.ring[2],
				castShadow = false,
			})
			local sheet = G.part(G.circle(0.66):rotateX(-math.pi / 2), HOLO_LOOK.sheet[1], {
				neon = true,
				transparency = 1 - HOLO_LOOK.sheet[2],
				castShadow = false,
			})
			rig.node("scan"):add(ringPart, sheet)
		end,
	},
}
