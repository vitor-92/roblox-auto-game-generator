--!nocheck
-- Skins of the ET Clonador (blocky toy style, docs/ART-STYLE.md; first ported from
-- packages/client/src/models/skins/et-cloner.ts). Colors and part names come from Models/et-cloner.luau.
-- 'torso' starts at the hips: the suit is a box 0.62 wide and 0.42 deep (front at z 0.21) from y 0.02
-- to 0.58, the belt at y 0.08, the collar at 0.6 and the shoulders at (±0.37, 0.5). 'head' sits at
-- y 0.64 of 'torso': the skull is 0.92 wide (x ±0.46) from y 0.04 to 0.7 (a slab on top to 0.78,
-- the chin slab down to -0.02), with the face at z 0.36: eyes at (±0.2, 0.38), mouth at (0.04, 0.18),
-- headband at 0.6. The crest and the antennae are on top, which is where hats sit, so skins leave it
-- alone. 'tank' holds two capsules on the back; 'tank-float' and 'tank-float-2' bob inside their
-- glass ('mini-clone' and 'mini-clone-2' are what floats there). The right hand is at
-- (0.02, -0.2, 0.38) of 'arm-right', the left one at (-0.04, -0.38, 0.06) of 'arm-left'.
-- His decoy wears the same skin, so nothing here may tell the original from the copy.

-- Colors of the original model.
local C = {
	head = 0xa6e84e,
	lid = 0x8ccf3e,
	neck = 0x93d846,
	leg = 0x6a3aa8,
	crest = 0x6fb43a,
	glow = 0xd2f76a,
	eyeWhite = 0xfdfdfd,
	eye = 0x2a1b3d,
	brow = 0x1d1a24,
	mouth = 0x1f2a1a,
	tooth = 0xffffff,
	band = 0x7a3fc4,
	coat = 0x8e4fd6,
	collar = 0xdcd3ee,
	socket = 0xc9bde6,
	gem = 0x5ff0f5,
	button = 0xffc928,
	belt = 0xf08c28,
	glove = 0x96d846,
	boot = 0x4b2a85,
	gun = 0xd5dbe3,
	gunDark = 0x5e4a86,
	muzzle = 0x4dd0e1,
	vial = 0x69f0ae,
	tankCap = 0x8a4fd0,
	tankMount = 0x4a3b63,
	glass = 0x6fe3ec,
	glassShine = 0xe8fff6,
	bubble = 0xd5fff0,
	mini = 0xb8f27a,
	miniEye = 0x2a1b3e,
}


-- Copies of the model's measures.
local HEAD_W, FACE_Z = 0.92, 0.36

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
	[C.gem] = true,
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
	-- Evil twin: the clone that went wrong (or the original?). Dark purple skin, red eyes, a black
	-- suit, toxic green in the capsules, and the goatee every evil twin has.
	["cloner-evil"] = {
		recolor = {
			[C.head] = 0x7a52a0,
			[C.lid] = 0x5f3d80,
			[C.neck] = 0x6c4891,
			[C.leg] = 0x1f1c24,
			[C.crest] = 0x3d2456,
			[C.glow] = 0xb2ff59,
			[C.eyeWhite] = 0xff5a4f,
			[C.eye] = 0x1a0d0d,
			[C.mouth] = 0x1d0f2b,
			[C.band] = 0x8e1b2a,
			[C.coat] = 0x29252e,
			[C.collar] = 0x3d3745,
			[C.socket] = 0x15121a,
			[C.gem] = 0xb2ff5a,
			[C.button] = 0x9be83d,
			[C.belt] = 0x8e1b2b,
			[C.glove] = 0x6f4a92,
			[C.boot] = 0x17141b,
			[C.gun] = 0x514a5e,
			[C.gunDark] = 0x25212c,
			[C.muzzle] = 0xb2ff5b,
			[C.vial] = 0x9be83e,
			[C.tankCap] = 0x3b3544,
			[C.tankMount] = 0x15121b,
			[C.glass] = 0x7fbf2a,
			[C.bubble] = 0xe6ff9c,
			[C.mini] = 0x9a78bd,
			[C.miniEye] = 0xe53936,
		},
		extras = function(rig, G, _P)
			local goatee = G.part(G.box(0.14, 0.18, 0.1), 0x17141b, { flat = true })
			goatee.position:set(0, -0.06, FACE_Z - 0.06)
			goatee.rotation.x = 0.3
			rig.node("head"):add(goatee)
		end,
	},

	-- Golden clone: the whole suit in polished gold with white trim (replaced the cloned sheep skin on
	-- 2026-11-17: the game has no animals).
	["cloner-gold"] = {
		recolor = {
			[C.coat] = 0xffc928,
			[C.band] = 0xfff1a8,
			[C.glove] = 0xfafafa,
			[C.boot] = 0xb8860b,
			[C.leg] = 0xe0a800,
			[C.belt] = 0xfafafa,
			[C.tankMount] = 0xffd54f,
		},
	},

	-- Hologram: all of him is a projection. Every part gets the skin's own see-through glowing look
	-- in green-cyan, and a scan ring sweeps up and down (on the model's 'scan' group).
	-- (The three.js scan-line stripes and the soft glow of the outline have no Scene3 equivalent.)
	["cloner-hologram"] = {
		extras = function(rig, G, _P)
			local root = rig.root or rig.node("__root__")
			root:traverse(function(node)
				if not node.geometry then
					return
				end
				if node.name == "tank-glass" or node.name == "tank-glass-2" then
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
